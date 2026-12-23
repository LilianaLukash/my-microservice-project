from django.test import TestCase


class HealthViewTests(TestCase):
    def test_root_reports_django_and_postgresql(self):
        response = self.client.get("/")
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, "Django is running")
        self.assertContains(response, "PostgreSQL connected")
