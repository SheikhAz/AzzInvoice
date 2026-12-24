"""
URL configuration for AzzInvoice project.
"""
from django.conf import settings
from django.contrib import admin
from django.shortcuts import redirect
from django.urls import path, include


# Only superusers can use the admin (by default any staff user can)
admin.site.has_permission = lambda request: (
    request.user.is_active and request.user.is_superuser
)


def home(request):
    if request.user.is_authenticated and request.user.is_superuser:
        return redirect('admin:index')
    return redirect(settings.FRONTEND_URL)


urlpatterns = [
    path('', home),
    path('admin/', admin.site.urls),
    path('api/auth/', include('quickbill.urls')),
    path('api/', include('quickbill.api_urls')),
]