"""API v1 end-points"""

from dj_rest_auth.registration.urls import urlpatterns as urlpatterns_registration
from dj_rest_auth.urls import urlpatterns as urlpatterns_rest_auth
from django.conf.urls import include
from django.urls import path
from drf_spectacular.views import (
    SpectacularAPIView,
    SpectacularRedocView,
    SpectacularSwaggerView,
)

from api.tokens.urls import urlpatterns as urlpatterns_token

from .auth.views import AccountViewSet
from .views import (
    ApiRoot,
    CertificateCRLFilesView,
    CertificateFilesView,
    CertificateInfoView,
    CertificateInstanceView,
    CertificateKeyView,
    CertificateListView,
    CertificateRenewView,
    NotFoundView,
)


class CertificateCrlFileView:
    pass


urlpatterns_apiv1 = [
    path("certificates/files/<int:pk>", CertificateFilesView.as_view(), name="certificate-files"),
    path("certificates/<int:pk>/download", CertificateFilesView.as_view(), name="certificate-download"),
    path("certificates/<int:pk>/crl", CertificateCRLFilesView.as_view(), name="certificate-crl"),
    path("certificates/<int:pk>/info", CertificateInfoView.as_view(), name="certificate-info"),
    path("certificates/<int:pk>/key", CertificateKeyView.as_view(), name="certificate-key"),
    path("certificates/<int:pk>/renew", CertificateRenewView.as_view(), name="certificate-renew"),
    path("certificates/<int:pk>", CertificateInstanceView.as_view(), name="certificate-instance"),
    path("certificates", CertificateListView.as_view(), name="certificates"),
    path("auth/", include(urlpatterns_token)),
    path("auth/", include(urlpatterns_rest_auth)),
    path(
        "auth/registration/account-email-verification-sent/",
        NotFoundView.as_view(),
        name="account_email_verification_sent",
    ),
    path("auth/registration/", include(urlpatterns_registration)),
    path("account/", AccountViewSet.as_view({"get": "retrieve", "delete": "destroy"}), name="account"),
]

# API Documentation endpoints
urlpatterns_docs = [
    path("schema/", SpectacularAPIView.as_view(), name="schema"),
    path("docs/", SpectacularSwaggerView.as_view(url_name="schema"), name="swagger-ui"),
    path("redoc/", SpectacularRedocView.as_view(url_name="schema"), name="redoc"),
]

urlpatterns = [
    path("v1/", include(urlpatterns_apiv1)),
    path("v1/", include(urlpatterns_docs)),
    path("", ApiRoot.as_view(urlpatterns_apiv1), name="api-root"),
]
