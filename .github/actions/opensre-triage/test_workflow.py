import re
import unittest
from pathlib import Path


class WorkflowSecurityTests(unittest.TestCase):
    def test_job_permissions_and_investigation_boundary(self):
        workflow = (
            Path(__file__).resolve().parents[2] / "workflows/opensre-triage-global.yml"
        ).read_text(encoding="utf-8")
        jobs = dict(
            re.findall(
                r"(?ms)^    (collect|secrets|investigate|post):\n(.*?)(?=^    [a-z]+:|\Z)",
                workflow,
            )
        )
        self.assertEqual(set(jobs), {"collect", "secrets", "investigate", "post"})
        for job, expected in {
            "collect": "            actions: read\n",
            "secrets": "            id-token: write\n",
            "investigate": "{}",
            "post": "            actions: read\n            id-token: write\n",
        }.items():
            match = re.search(
                r"(?m)^        permissions:(?: (\{\})\n|\n((?: {12}[a-z-]+: (?:read|write)\n)+))",
                jobs[job],
            )
            self.assertIsNotNone(match, job)
            self.assertEqual(match.group(1) or match.group(2), expected, job)

        self.assertNotIn("SLACK_BOT_TOKEN", jobs["investigate"])
        self.assertNotIn("GITHUB_TOKEN:", jobs["investigate"])
        self.assertNotIn("VAULT_TOKEN:", jobs["investigate"])
        self.assertNotIn("ACTIONS_ID_TOKEN", jobs["investigate"])
        self.assertNotIn("id-token: write", jobs["investigate"])
        self.assertIn("vault-wrapped-secrets/unwrap@", jobs["investigate"])
        self.assertNotIn("actions/checkout@", jobs["secrets"])
        for job in ("collect", "investigate", "post"):
            self.assertIn("persist-credentials: false", jobs[job])


if __name__ == "__main__":
    unittest.main()
