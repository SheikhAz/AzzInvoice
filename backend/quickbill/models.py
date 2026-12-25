from django.conf import settings
from django.db import models
from datetime import timedelta

class Profile(models.Model):
    user = models.OneToOneField(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='profile')
    phone = models.CharField(max_length=10, unique=True, null=True, blank=True)  # 10-digit mobile
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return f'{self.user.username} ({self.phone or self.user.email})'


class Business(models.Model):
    """One shop profile ("Set up your shop" page). A user can own several."""
    owner = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='businesses')
    client_id = models.CharField(max_length=64)  # id the React app generates, e.g. "biz_ab12cd"
    name = models.CharField(max_length=200)
    owner_name = models.CharField(max_length=200, blank=True)
    non_gst = models.BooleanField(default=False)
    gstin = models.CharField(max_length=15, blank=True)
    address = models.TextField(blank=True)
    state_code = models.CharField(max_length=2, blank=True)
    phone = models.CharField(max_length=15, blank=True)
    bank_holder = models.CharField(max_length=200, blank=True)
    bank_name = models.CharField(max_length=200, blank=True)
    bank_account = models.CharField(max_length=30, blank=True)
    bank_ifsc = models.CharField(max_length=11, blank=True)
    upi = models.CharField(max_length=100, blank=True)
    upi_qr = models.TextField(blank=True)  # data: URL of the QR image (the app limits it to 400 KB)
    invoice_prefix = models.CharField(max_length=30, default='')
    next_number = models.PositiveIntegerField(default=1)
    paper = models.CharField(max_length=10, default='a4')
    show_bank = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        constraints = [models.UniqueConstraint(fields=['owner', 'client_id'], name='unique_business_per_owner')]
        ordering = ['created_at']

    def __str__(self):
        return f'{self.name} ({self.owner})'

class GstDirectory(models.Model):
    """Shared, public GST registry data (not private to any user). Filled only from the GST provider's answers."""
    gstin = models.CharField(max_length=15, unique=True)  # unique => B-tree index: O(log n) lookup by GSTIN
    legal_name = models.CharField(max_length=300, blank=True)
    trade_name = models.CharField(max_length=300, blank=True)
    address = models.TextField(blank=True)
    state_code = models.CharField(max_length=2, blank=True)
    status = models.CharField(max_length=30, blank=True)
    fetched_at = models.DateTimeField()                      # when the provider last confirmed it
    updated_at = models.DateTimeField(auto_now=True)         # drives incremental download to devices

    class Meta:
        indexes = [models.Index(fields=['updated_at', 'id'], name='gstdir_sync_idx')]

    def expires_at(self):
        return self.fetched_at + timedelta(days=settings.GST_CACHE_DAYS)

    def public(self):
        return {'gstin': self.gstin, 'legalName': self.legal_name, 'tradeName': self.trade_name,
                'address': self.address, 'stateCode': self.state_code, 'status': self.status,
                'expiresAt': self.expires_at().isoformat()}

class GstWatch(models.Model):
    owner = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='gst_watch')
    gstin = models.ForeignKey(GstDirectory, to_field='gstin', db_column='gstin', db_constraint=False,
                              on_delete=models.DO_NOTHING, related_name='watchers')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [models.UniqueConstraint(fields=['owner', 'gstin'], name='unique_gst_watch')]  # also the index

class SyncRecord(models.Model):
    """One customer, product or invoice of one user. Every query must filter on owner."""
    KINDS = [('customer', 'customer'), ('product', 'product'), ('invoice', 'invoice')]
    owner = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='sync_records')
    business_id = models.CharField(max_length=64)
    kind = models.CharField(max_length=10, choices=KINDS)
    client_id = models.CharField(max_length=64)
    data = models.JSONField(default=dict)
    device_id = models.CharField(max_length=64, blank=True)  # creator; only it may change an invoice
    deleted = models.BooleanField(default=False)             # kept so other devices remove it too
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        constraints = [models.UniqueConstraint(fields=['owner', 'business_id', 'kind', 'client_id'], name='unique_sync_record')]
        indexes = [models.Index(fields=['owner', 'updated_at', 'id'], name='sync_owner_idx')]
