"""Schema preprocessing hooks for drf-spectacular"""


def preprocess_schema_paths(endpoints):
    """
    Fix inconsistent paths in the schema.

    Some third-party endpoints (like dj-rest-auth) don't include the /api/v1 prefix.
    This hook ensures all paths have the correct /api/v1 prefix.
    """
    fixed_endpoints = []

    for (path, path_regex, method, callback) in endpoints:
        # If path doesn't start with /api/v1/, add it
        if not path.startswith("/api/v1/"):
            fixed_path = f"/api/v1{path}"
        else:
            fixed_path = path

        fixed_endpoints.append((fixed_path, path_regex, method, callback))

    return fixed_endpoints
