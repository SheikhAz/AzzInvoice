import json
import logging
import re
import urllib.error
import urllib.request
from datetime import timedelta

from django.conf import settings
from django.db import transaction
from django.db.models import FilteredRelation, Q
from django.db.models.functions import Greatest
from django.utils import timezone
from django.utils.dateparse import parse_datetime
from rest_framework import status
from rest_framework.authtoken.models import Token
from rest_framework.decorators import api_view, permission_classes, throttle_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle

from .models import Business, GstDirectory, GstWatch, SyncRecord
from .serializers import BusinessSerializer, LoginSerializer, SignupSerializer, UserSerializer

logger = logging.getLogger(__name__)

GSTIN_RE = re.compile(r'^\d{2}[A-Z]{5}\d{4}[A-Z][1-9A-Z]Z[0-9A-Z]$')
MAX_WATCH = 20000  # GSTINs one account may register for download


class AuthThrottle(ScopedRateThrottle):
    scope_attr = 'throttle_scope'


# --- Auth ---------------------------------------------------------------------

def _session(user, http_status=status.HTTP_200_OK):
    token, _ = Token.objects.get_or_create(user=user)
    return Response({'token': token.key, 'user': UserSerializer(user).data}, status=http_status)


@api_view(['POST'])
@permission_classes([AllowAny])
@throttle_classes([AuthThrottle])
def signup(request):
    s = SignupSerializer(data=request.data)
    s.is_valid(raise_exception=True)
    return _session(s.save(), status.HTTP_201_CREATED)


@api_view(['POST'])
@permission_classes([AllowAny])
@throttle_classes([AuthThrottle])
def login(request):
    s = LoginSerializer(data=request.data)
    s.is_valid(raise_exception=True)
    return _session(s.validated_data['user'])


@api_view(['POST'])
def logout(request):
    Token.objects.filter(user=request.user).delete()
    return Response(status=status.HTTP_204_NO_CONTENT)


@api_view(['GET'])
def me(request):
    return Response({'user': UserSerializer(request.user).data})


signup.cls.throttle_scope = login.cls.throttle_scope = 'auth'


# --- Businesses ("Set up your shop") --------------------------------------------

@api_view(['GET'])
def business_list(request):
    qs = Business.objects.filter(owner=request.user)
    return Response(BusinessSerializer(qs, many=True).data)


@api_view(['PUT', 'DELETE'])
def business_detail(request, client_id):
    """PUT creates the shop if it is new, otherwise updates it (the app may be offline and sync later)."""
    obj = Business.objects.filter(owner=request.user, client_id=client_id).first()
    if request.method == 'DELETE':
        if obj:
            obj.delete()
        return Response(status=status.HTTP_204_NO_CONTENT)
    s = BusinessSerializer(obj, data={**request.data, 'id': client_id}, partial=obj is not None)
    s.is_valid(raise_exception=True)
    s.save(owner=request.user)
    return Response(s.data, status=status.HTTP_200_OK if obj else status.HTTP_201_CREATED)


# --- GST lookup -----------------------------------------------------------------

def _provider(gstin):
    """Ask the GST provider. Returns (data, None) or (None, (http_status, message, why))."""
    url = f'{settings.GST_API_URL.rstrip("/")}/{gstin}'
    req = urllib.request.Request(url, headers={
        'x-api-key': settings.GST_API_KEY, 'Accept': 'application/json',
        'User-Agent': 'Mozilla/5.0 (compatible; BillioBackend/1.0)'})
    try:
        with urllib.request.urlopen(req, timeout=15) as r:
            return (json.load(r).get('data') or {}), None
    except urllib.error.HTTPError as e:
        why = f'provider answered {e.code}: {e.read()[:200].decode("utf-8", "replace")}'
        if e.code == 404:
            return None, (404, 'No business found for this GSTIN', why)
        if e.code in (401, 402, 403):
            return None, (503, 'GST lookup is not available right now', why)
        return None, (502, 'The lookup did not answer', why)
    except Exception as e:
        return None, (502, 'The lookup did not answer', repr(e))


@api_view(['GET'])
@throttle_classes([AuthThrottle])
def gst_lookup(request):
    """1) shared database (indexed)  2) provider API, then remember the answer for everyone."""
    gstin = request.query_params.get('gstin', '').strip().upper()
    if not GSTIN_RE.match(gstin):
        return Response({'detail': 'Enter a valid GSTIN'}, status=400)

    def answer(r, source):
        GstWatch.objects.get_or_create(owner=request.user, gstin_id=gstin)  # this user's devices may now download it
        return Response({**r.public(), 'source': source})

    row = GstDirectory.objects.filter(gstin=gstin).first()
    if row and row.fetched_at > timezone.now() - timedelta(days=settings.GST_CACHE_DAYS):
        return answer(row, 'database')

    if not (settings.GST_API_URL and settings.GST_API_KEY):
        if row:
            return answer(row, 'database')
        return Response({'detail': 'GST lookup is not configured'}, status=503)

    data, err = _provider(gstin)
    if err:
        code, message, why = err
        logger.error('GST lookup failed (%s) gstin=%s', why, gstin)
        if row:  # stale beats nothing
            return answer(row, 'database')
        body = {'detail': message}
        if settings.DEBUG:
            body['debug'] = why  # shows up in the browser Network tab > Preview
        return Response(body, status=code)

    row, _ = GstDirectory.objects.update_or_create(gstin=gstin, defaults={
        'legal_name': (data.get('legal_name') or '')[:300], 'trade_name': (data.get('trade_name') or '')[:300],
        'address': data.get('address') or '', 'state_code': data.get('state_code') or gstin[:2],
        'status': (data.get('status') or '')[:30], 'fetched_at': timezone.now()})
    return answer(row, 'provider')


@api_view(['POST'])
def gst_watch(request):
    """The app lists its customers' GSTINs. Returns how many were new to this account."""
    raw = request.data.get('gstins')
    if not isinstance(raw, list) or len(raw) > 500:
        return Response({'detail': 'Send up to 500 GSTINs at a time'}, status=400)
    wanted = {g.strip().upper() for g in raw if isinstance(g, str)}
    wanted = {g for g in wanted if GSTIN_RE.match(g)}
    have = set(GstWatch.objects.filter(owner=request.user, gstin__in=wanted).values_list('gstin', flat=True))
    new = wanted - have
    if GstWatch.objects.filter(owner=request.user).count() + len(new) > MAX_WATCH:
        return Response({'detail': 'Too many saved GSTINs'}, status=400)
    GstWatch.objects.bulk_create([GstWatch(owner=request.user, gstin_id=g) for g in new], ignore_conflicts=True)
    return Response({'added': len(new)})


@api_view(['GET'])
def gst_directory(request):
    """Incremental download for devices, limited to this user's own GSTINs (customers + looked up).
    Cursor key = the later of "row refreshed" and "GSTIN added to this account", so both are picked up."""
    try:
        limit = max(1, min(int(request.query_params.get('limit', 500)), 1000))
        after = int(request.query_params.get('after') or 0)
    except ValueError:
        return Response({'detail': 'Bad paging values'}, status=400)
    since = parse_datetime(request.query_params.get('since', '') or '')
    qs = (GstDirectory.objects
          .annotate(w=FilteredRelation('watchers', condition=Q(watchers__owner=request.user)))
          .filter(w__isnull=False)
          .annotate(sk=Greatest('updated_at', 'w__created_at'))
          .order_by('sk', 'id'))
    if since:
        qs = qs.filter(Q(sk__gt=since) | Q(sk=since, id__gt=after))
    rows = list(qs[:limit + 1])
    more, rows = len(rows) > limit, rows[:limit]
    nxt = {'since': rows[-1].sk.isoformat(), 'after': rows[-1].id} if rows else None
    return Response({'results': [r.public() for r in rows], 'next': nxt, 'more': more})


gst_lookup.cls.throttle_scope = 'gst'

# --- Sync (customers, products, invoices; always limited to request.user) -------

SYNC_KINDS = {'customer', 'product', 'invoice'}
MAX_SYNC_BATCH = 100
MAX_RECORD_BYTES = 100_000


def _valid_change(c):
    if not isinstance(c, dict) or c.get('kind') not in SYNC_KINDS:
        return False
    if not all(isinstance(c.get(k), str) and 0 < len(c[k]) <= 64 for k in ('biz', 'id')):
        return False
    if c.get('deleted'):
        return True
    data = c.get('data')
    return isinstance(data, dict) and data.get('id') == c['id'] and len(json.dumps(data)) <= MAX_RECORD_BYTES


@api_view(['GET', 'POST'])
def sync(request):
    if request.method == 'POST':
        return _sync_push(request)
    try:
        offset = max(0, int(request.query_params.get('offset') or 0))
    except ValueError:
        return Response({'detail': 'Bad paging values'}, status=400)
    qs = SyncRecord.objects.filter(owner=request.user).order_by('updated_at', 'id')
    since = parse_datetime(request.query_params.get('since', '') or '')
    if since:  # small overlap so a write that committed late is not missed
        qs = qs.filter(updated_at__gte=since - timedelta(seconds=30))
    rows = list(qs[offset:offset + 501])
    more, rows = len(rows) > 500, rows[:500]
    return Response({
        'results': [{'biz': r.business_id, 'kind': r.kind, 'id': r.client_id, 'deleted': r.deleted,
                     'data': None if r.deleted else r.data} for r in rows],
        'cursor': rows[-1].updated_at.isoformat() if rows else None,
        'more': more,
    })


def _sync_push(request):
    device = request.data.get('device')
    changes = request.data.get('changes')
    if not (isinstance(device, str) and 0 < len(device) <= 64):
        return Response({'detail': 'Missing device id'}, status=400)
    if not (isinstance(changes, list) and len(changes) <= MAX_SYNC_BATCH and all(map(_valid_change, changes))):
        return Response({'detail': 'Bad sync data'}, status=400)
    rejected = []
    with transaction.atomic():
        for c in changes:
            key = {'owner': request.user, 'business_id': c['biz'], 'kind': c['kind'], 'client_id': c['id']}
            row = SyncRecord.objects.select_for_update().filter(**key).first()
            if row and row.kind == 'invoice' and row.device_id != device:
                rejected.append({'biz': c['biz'], 'kind': c['kind'], 'id': c['id']})
                continue
            row = row or SyncRecord(**key, device_id=device)
            row.deleted = bool(c.get('deleted'))
            row.data = {} if row.deleted else c['data']
            if row.kind == 'invoice' and not row.deleted:
                row.data = {**row.data, 'deviceId': row.device_id}
            row.save()
    return Response({'rejected': rejected})
