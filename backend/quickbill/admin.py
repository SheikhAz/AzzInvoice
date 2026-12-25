from django.contrib import admin
from .models import Profile ,Business ,GstDirectory, SyncRecord


@admin.register(Profile)
class ProfileAdmin(admin.ModelAdmin):
    list_display = ('user', 'phone', 'created_at')
    search_fields = ('user__username', 'user__email', 'phone')

@admin.register(Business)
class BusinessAdmin(admin.ModelAdmin):
    list_display = ('name', 'owner', 'gstin', 'phone', 'state_code', 'created_at')
    search_fields = ('name', 'gstin', 'phone', 'owner__username')

@admin.register(GstDirectory)
class GstDirectoryAdmin(admin.ModelAdmin):
    list_display = ('gstin', 'legal_name', 'status', 'fetched_at')
    search_fields = ('gstin', 'legal_name', 'trade_name')

@admin.register(SyncRecord)
class SyncRecordAdmin(admin.ModelAdmin):
    """Synced customers, products and invoices. Read-only: edits here could break device sync."""
    list_display = ('owner', 'kind', 'title', 'business_id', 'deleted', 'updated_at')
    list_filter = ('kind', 'deleted', 'owner')
    search_fields = ('owner__username', 'client_id', 'data')
    ordering = ('-updated_at',)
    list_select_related = ('owner',)

    @admin.display(description='Name / number')
    def title(self, r):
        d = r.data
        return d.get('number') or d.get('legalName') or d.get('name') or r.client_id

    def has_add_permission(self, request):
        return False

    def has_change_permission(self, request, obj=None):
        return False
