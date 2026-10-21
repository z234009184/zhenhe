#include "../../ios/Classes/SPCancellation.hpp"
#include <cassert>
#include <future>
#include <iostream>
using namespace danbo;
int main() {
  BytePipe pipe;
  std::promise<void> entered;
  auto reading = std::async(std::launch::async, [&] {
    entered.set_value(); unsigned char out[8]; return pipe.read(out, sizeof(out));
  });
  entered.get_future().wait(); pipe.cancel();
  assert(reading.wait_for(std::chrono::seconds(1)) == std::future_status::ready);
  assert(reading.get() == -1);
  const unsigned char payload[] = {1, 2, 3, 4, 5, 6};
  BytePipe bounded(4);
  auto writing = std::async(std::launch::async, [&] {
    bool ok = bounded.append(payload, 6); bounded.finish(); return ok;
  });
  unsigned char out[8];
  assert(bounded.read(out, 4) == 4); assert(out[0] == 1 && out[3] == 4);
  assert(bounded.read(out, 4) == 2); assert(out[0] == 5 && out[1] == 6);
  assert(writing.get()); assert(bounded.read(out, 4) == 0);
  RequestGate gate; int responses = 0;
  gate.cancel(); assert(!gate.deliver([&] { responses++; })); assert(responses == 0);
  assert(!gate.finish([&] { responses++; })); assert(responses == 0);
  RequestGate finished;
  assert(finished.finish([&] { responses++; }));
  assert(!finished.cancel()); // 完成之后的迟到取消不能污染仍有效的共享流。
  assert(!finished.deliver([&] { responses++; })); assert(responses == 1);
  RequestGate reentrant;
  auto retiring = std::async(std::launch::async, [&] {
    return reentrant.finish([&] { assert(!reentrant.cancel()); });
  });
  assert(retiring.wait_for(std::chrono::seconds(1)) == std::future_status::ready);
  assert(retiring.get());
  std::cout << "iOS 阻塞取消、流边界及迟到响应回归通过\n";
}
