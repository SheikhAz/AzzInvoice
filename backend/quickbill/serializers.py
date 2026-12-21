import re

from django.contrib.auth import authenticate, get_user_model
from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError as DjangoValidationError
from django.core.validators import validate_email
from rest_framework import serializers
from .models import Profile ,Business

User = get_user_model()
MOBILE = re.compile(r'^[6-9]\d{9}$')


def normalize_login(raw: str) -> str:
    """Email (lower-cased) or 10-digit Indian mobile. Anything else is rejected."""
    value = (raw or '').strip()
    if '@' in value:
        try:
            validate_email(value)
        except DjangoValidationError:
            raise serializers.ValidationError('Enter a valid email address')
        return value.lower()
    digits = re.sub(r'[\s-]', '', value)
    digits = re.sub(r'^(\+91|91|0)(?=\d{10}$)', '', digits)
    if not MOBILE.match(digits):
        raise serializers.ValidationError('Enter a 10-digit mobile number or an email')
    return digits


class SignupSerializer(serializers.Serializer):
    login = serializers.CharField()
    password = serializers.CharField(write_only=True, trim_whitespace=False)

    def validate_login(self, value):
        login = normalize_login(value)
        if User.objects.filter(username=login).exists():
            raise serializers.ValidationError('An account with this mobile or email already exists. Log in instead.')
        return login

    def validate_password(self, value):
        if len(value) < 6:
            raise serializers.ValidationError('At least 6 characters')
        return value

    def create(self, data):
            login = data['login']
            is_mail = '@' in login
            user = User(username=login, email=login if is_mail else '')
            user.set_password(data['password'])
            user.save()
            Profile.objects.create(user=user, phone=None if is_mail else login)
            return user


class LoginSerializer(serializers.Serializer):
    login = serializers.CharField()
    password = serializers.CharField(write_only=True, trim_whitespace=False)

    def validate(self, data):
        login = normalize_login(data['login'])
        user = authenticate(username=login, password=data['password'])
        if not user or not user.is_active:
            raise serializers.ValidationError({'password': 'That mobile or email and password do not match'})
        data['user'] = user
        return data


class UserSerializer(serializers.ModelSerializer):
    login = serializers.CharField(source='username')
    phone = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = ['id', 'login', 'email', 'phone']

    def get_phone(self, user):
        profile = getattr(user, 'profile', None)
        return profile.phone if profile else None

class BusinessSerializer(serializers.ModelSerializer):
    """Speaks the same shape as the React app's business object (id, stateCode, bank{...}, ...)."""
    id = serializers.CharField(source='client_id', max_length=64)
    owner = serializers.CharField(source='owner_name', allow_blank=True, required=False)
    nonGst = serializers.BooleanField(source='non_gst', required=False)
    stateCode = serializers.CharField(source='state_code', allow_blank=True, required=False)
    upiQr = serializers.CharField(source='upi_qr', allow_blank=True, required=False)
    prefix = serializers.CharField(source='invoice_prefix', allow_blank=True, required=False)
    next = serializers.IntegerField(source='next_number', min_value=1, required=False)
    showBank = serializers.BooleanField(source='show_bank', required=False)
    bank = serializers.SerializerMethodField()

    class Meta:
        model = Business
        fields = ['id', 'name', 'owner', 'nonGst', 'gstin', 'address', 'stateCode', 'phone', 'upi', 'upiQr',
                  'prefix', 'next', 'paper', 'showBank', 'bank']
        extra_kwargs = {f: {'required': False, 'allow_blank': True} for f in ['gstin', 'address', 'phone', 'upi', 'paper']}

    def get_bank(self, b):
        return {'holder': b.bank_holder, 'bank': b.bank_name, 'account': b.bank_account, 'ifsc': b.bank_ifsc}

    def validate_name(self, v):
        if not v.strip():
            raise serializers.ValidationError('Enter your shop name')
        return v.strip()

    def validate_gstin(self, v):
        v = v.strip().upper()
        if v and not re.match(r'^\d{2}[A-Z]{5}\d{4}[A-Z][1-9A-Z]Z[0-9A-Z]$', v):
            raise serializers.ValidationError('Enter a valid GSTIN')
        return v

    def to_internal_value(self, data):
        out = super().to_internal_value(data)
        bank = data.get('bank') or {}
        if isinstance(bank, dict):
            for src, dst in (('holder', 'bank_holder'), ('bank', 'bank_name'), ('account', 'bank_account'), ('ifsc', 'bank_ifsc')):
                if src in bank:
                    out[dst] = str(bank[src] or '')[:200]
        return out