from django.contrib import admin
from .models import Profile ,Business ,GstDirectory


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