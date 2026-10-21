#pragma once
#include <cstddef>
#include <functional>
#include <mutex>
#include <condition_variable>
#include <deque>
#include <algorithm>
#include <chrono>
namespace danbo {
class BytePipe {
 public:
  explicit BytePipe(size_t capacity = 1024 * 1024) : capacity_(capacity) {}
  bool append(const unsigned char* data, size_t size) {
    std::unique_lock<std::mutex> lock(mutex_);
    size_t written = 0;
    while (written < size) {
      condition_.wait(lock, [&] { return failed_ || bytes_.size() < capacity_; });
      if (failed_) return false;
      const auto n = std::min(size - written, capacity_ - bytes_.size());
      bytes_.insert(bytes_.end(), data + written, data + written + n);
      written += n; condition_.notify_all();
    }
    return true;
  }
  long read(unsigned char* out, size_t size) {
    if (!size) return 0;
    std::unique_lock<std::mutex> lock(mutex_);
    if (!condition_.wait_for(lock, std::chrono::seconds(30), [&] {
      return failed_ || finished_ || !bytes_.empty();
    })) { failed_ = true; condition_.notify_all(); }
    if (failed_) return -1;
    const auto n = std::min(size, bytes_.size());
    for (size_t i = 0; i < n; ++i) { out[i] = bytes_.front(); bytes_.pop_front(); }
    condition_.notify_all(); return static_cast<long>(n);
  }
  void finish() { std::lock_guard<std::mutex> lock(mutex_); finished_ = true; condition_.notify_all(); }
  void cancel() { std::lock_guard<std::mutex> lock(mutex_); failed_ = true; bytes_.clear(); condition_.notify_all(); }
 private:
  size_t capacity_; std::mutex mutex_; std::condition_variable condition_;
  std::deque<unsigned char> bytes_; bool finished_ = false, failed_ = false;
};
class RequestGate {
 public:
  bool deliver(const std::function<void()>& callback) {
    std::lock_guard<std::recursive_mutex> lock(mutex_); if (cancelled_ || retired_) return false;
    callback(); return true;
  }
  bool cancel() {
    std::lock_guard<std::recursive_mutex> lock(mutex_);
    if (retired_) return false; cancelled_ = true; return true;
  }
  bool finish(const std::function<void()>& callback) {
    std::lock_guard<std::recursive_mutex> lock(mutex_); retired_ = true;
    if (cancelled_) return false; callback(); return true;
  }
  bool cancelled() const { std::lock_guard<std::recursive_mutex> lock(mutex_); return cancelled_; }
 private:
  mutable std::recursive_mutex mutex_; bool cancelled_ = false, retired_ = false;
};
}
