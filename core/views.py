from django.db import connection
from django.http import HttpResponse


def health(request):
    """Confirm that Django is running and PostgreSQL is reachable."""
    try:
        with connection.cursor() as cursor:
            cursor.execute("SELECT 1")
            cursor.fetchone()
        database_status = "connected"
        status_code = 200
        headline = "Django is running"
    except Exception as exc:  # pragma: no cover - exercised only on DB outage
        database_status = f"unavailable ({exc})"
        status_code = 503
        headline = "Django is running, but PostgreSQL is unavailable"

    body = f"""<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <title>{headline}</title>
</head>
<body>
    <h1>{headline}</h1>
    <p>Application: Django</p>
    <p>Database: PostgreSQL {database_status}</p>
</body>
</html>
"""
    return HttpResponse(body, status=status_code, content_type="text/html; charset=utf-8")
