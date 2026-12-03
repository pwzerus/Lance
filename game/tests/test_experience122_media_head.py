"""Offline HEAD-resolution tests using temporary fake Git metadata only.

Run: python -B -S game/tests/test_experience122_media_head.py
No Git executable, engine, historical logs or actual repository writes.
"""
from pathlib import Path
import tempfile
import unittest

from prepare_experience122_media import create, read_head


class MediaHeadTests(unittest.TestCase):
    SHA = "1234567890abcdef1234567890abcdef12345678"
    OLD = "abcdef1234567890abcdef1234567890abcdef12"
    REF = "refs/heads/codex/v0.5"

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="experience122-head-")
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.root = self.base / "checkout"
        self.root.mkdir()
        self.git = self.root / ".git"
        self.git.mkdir()
        self.write(self.git / "HEAD", "ref: " + self.REF + "\n")

    def write(self, path, value):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(value, encoding="utf-8")

    def loose(self, directory=None, value=None):
        self.write((directory or self.git) / self.REF, (value or self.SHA) + "\n")

    def packed(self, directory=None, value=None):
        self.write((directory or self.git) / "packed-refs",
                   "# pack-refs with: peeled fully-peeled sorted\n\n"
                   + self.OLD + " refs/tags/v0\n^" + self.OLD + "\n"
                   + (value or self.SHA) + " " + self.REF + "\n")

    def worktree(self, absolute=False):
        # This fixture owns all paths; never touch the real checkout's .git.
        linked = self.base / "shared metadata" / "worktrees" / "qa"
        linked.mkdir(parents=True)
        (self.git / "HEAD").unlink()
        self.git.rmdir()
        value = str(linked) if absolute else "../shared metadata/worktrees/qa"
        self.write(self.git, "gitdir: " + value + "\n")
        self.write(linked / "HEAD", "ref: " + self.REF + "\n")
        common = linked.parents[1]
        self.write(linked / "commondir", (str(common) if absolute else "../..") + "\n")
        return linked, common

    def test_loose(self):
        self.loose()
        self.assertEqual(read_head(self.root), self.SHA)

    def test_packed_with_comments_and_peeled_tag(self):
        self.packed()
        self.assertEqual(read_head(self.root), self.SHA)

    def test_loose_wins_over_stale_packed_ref(self):
        self.loose()
        self.packed(value=self.OLD)
        self.assertEqual(read_head(self.root), self.SHA)

    def test_invalid_loose_does_not_fall_back(self):
        self.loose(value="invalid")
        self.packed()
        with self.assertRaisesRegex(ValueError, "Invalid repository HEAD"):
            read_head(self.root)

    def test_duplicate_packed_branch_rejected(self):
        self.packed()
        with (self.git / "packed-refs").open("a", encoding="ascii") as stream:
            stream.write(self.OLD + " " + self.REF + "\n")
        with self.assertRaisesRegex(ValueError, "uniquely resolve"):
            read_head(self.root)

    def test_missing_packed_branch_rejected(self):
        self.write(self.git / "packed-refs", self.SHA + " refs/heads/main\n")
        with self.assertRaisesRegex(ValueError, "uniquely resolve"):
            read_head(self.root)

    def test_invalid_packed_hash_rejected(self):
        self.packed(value="0" * 39)
        with self.assertRaisesRegex(ValueError, "Invalid repository HEAD"):
            read_head(self.root)

    def test_wrong_branch_rejected(self):
        self.write(self.git / "HEAD", "ref: refs/heads/main\n")
        with self.assertRaisesRegex(ValueError, "Unexpected development branch"):
            read_head(self.root)

    def test_detached_head_rejected(self):
        self.write(self.git / "HEAD", self.SHA + "\n")
        with self.assertRaisesRegex(ValueError, "Unexpected development branch"):
            read_head(self.root)

    def test_relative_worktree_reads_common_loose_ref(self):
        linked, common = self.worktree()
        self.loose(common)
        self.loose(linked, self.OLD)  # A private branch ref is not authoritative.
        self.assertEqual(read_head(self.root), self.SHA)

    def test_relative_worktree_reads_common_packed_ref(self):
        linked, common = self.worktree()
        self.packed(common)
        self.packed(linked, self.OLD)
        self.assertEqual(read_head(self.root), self.SHA)

    def test_absolute_worktree_pointers(self):
        _, common = self.worktree(absolute=True)
        self.loose(common)
        self.assertEqual(read_head(self.root), self.SHA)

    def test_separate_git_directory_without_commondir(self):
        linked, _ = self.worktree()
        (linked / "commondir").unlink()
        self.loose(linked)
        self.assertEqual(read_head(self.root), self.SHA)

    def test_invalid_git_pointer_rejected(self):
        self.worktree()
        self.write(self.git, "gitdir: ../a\ngitdir: ../b\n")
        with self.assertRaisesRegex(ValueError, "Invalid .git directory pointer"):
            read_head(self.root)

    def test_empty_common_pointer_rejected(self):
        linked, _ = self.worktree()
        self.write(linked / "commondir", "\n")
        with self.assertRaisesRegex(ValueError, "common directory pointer"):
            read_head(self.root)

    def test_missing_common_directory_rejected(self):
        linked, _ = self.worktree()
        self.write(linked / "commondir", "../../missing\n")
        with self.assertRaisesRegex(ValueError, "Missing Git common"):
            read_head(self.root)

    def test_worktree_head_not_common_head(self):
        linked, common = self.worktree()
        self.write(common / "HEAD", "ref: refs/heads/main\n")
        self.loose(common)
        self.assertEqual(read_head(self.root), self.SHA)
        self.write(linked / "HEAD", self.OLD + "\n")
        with self.assertRaisesRegex(ValueError, "Unexpected development branch"):
            read_head(self.root)

    def test_create_still_rejects_other_requested_revision(self):
        self.packed()
        with self.assertRaisesRegex(ValueError, "Requested revision is not current HEAD"):
            create(self.root, self.OLD, "isolated")


if __name__ == "__main__":
    unittest.main(verbosity=2)
