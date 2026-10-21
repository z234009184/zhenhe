"""确保播放器清理时限覆盖有界的解密读取和 HTTP 收尾。"""
import pathlib
import re
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[2]


def seconds(pattern: str, path: pathlib.Path) -> int:
    match = re.search(pattern, path.read_text())
    if not match:
        raise AssertionError(f"未找到超时配置：{path.name}")
    return int(match.group(1))


class CleanupTimeoutPolicyTest(unittest.TestCase):
    def test_cleanup_deadline_outlives_bounded_read_and_http_shutdown(self):
        read_timeout = seconds(
            r"wait_for\(lock,\s*std::chrono::seconds\((\d+)\)",
            ROOT / "ios/Classes/SPCancellation.hpp",
        )
        http_shutdown_timeout = seconds(
            r"dateWithTimeIntervalSinceNow:(\d+)",
            ROOT / "ios/Classes/SPHttpTransport.mm",
        )
        cleanup_deadline = seconds(
            r"scheduledTimerWithTimeInterval:(\d+)",
            ROOT / "ios/Classes/SPNativePlayback.mm",
        )

        self.assertGreater(
            cleanup_deadline,
            read_timeout + http_shutdown_timeout,
            "播放器超时早于底层有界收尾完成，会误报清理失败",
        )


if __name__ == "__main__":
    unittest.main()
