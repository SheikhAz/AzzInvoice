from django.urls import path

from . import views

urlpatterns = [
    path('businesses/', views.business_list),
    path('businesses/<str:client_id>/', views.business_detail),
    path('sync/', views.sync),
    path('gst/lookup/', views.gst_lookup),
    path('gst/watch/', views.gst_watch),
    path('gst/directory/', views.gst_directory),
]