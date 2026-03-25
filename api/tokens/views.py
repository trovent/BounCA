from copy import deepcopy

from drf_spectacular.utils import extend_schema, extend_schema_view
from rest_framework import mixins, status
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.viewsets import GenericViewSet

from api.models import AuthorisedApp
from api.tokens.serializers import AuthorisedAppSerializer
from api.views import APIPageNumberPagination


@extend_schema_view(
    list=extend_schema(
        summary="List API tokens",
        description="List all API tokens (AuthorisedApps) for the authenticated user. "
        "These tokens are used for app-to-app authentication.",
        tags=["authentication"],
    ),
    create=extend_schema(
        summary="Create API token",
        description="Create a new API token for automated access. "
        "The token is auto-generated and returned only once.",
        tags=["authentication"],
    ),
    retrieve=extend_schema(
        summary="Get API token",
        description="Retrieve details of a specific API token.",
        tags=["authentication"],
    ),
    destroy=extend_schema(
        summary="Delete API token",
        description="Revoke and delete an API token. This action cannot be undone.",
        tags=["authentication"],
    ),
)
class AuthorisedAppViewSet(
    mixins.CreateModelMixin, mixins.RetrieveModelMixin, mixins.DestroyModelMixin, mixins.ListModelMixin, GenericViewSet
):
    """
    API Token management for automated certificate provisioning.

    Tokens are used with the X-AUTH-TOKEN header for app-to-app authentication.
    """

    serializer_class = AuthorisedAppSerializer
    pagination_class = APIPageNumberPagination
    permission_classes = [
        IsAuthenticated,
    ]

    def get_queryset(self):
        return AuthorisedApp.objects.filter(user=self.request.user)

    def create(self, request, *args, **kwargs):
        data = deepcopy(request.data)
        data["user"] = self.request.user.id
        serializer = self.get_serializer(data=data)

        serializer.is_valid(raise_exception=True)
        self.perform_create(serializer)
        headers = self.get_success_headers(serializer.data)
        return Response(serializer.data, status=status.HTTP_201_CREATED, headers=headers)
