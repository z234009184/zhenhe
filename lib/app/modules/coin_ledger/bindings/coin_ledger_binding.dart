import 'package:get/get.dart';

import '../controllers/coin_ledger_controller.dart';

class CoinLedgerBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<CoinLedgerController>(() => CoinLedgerController());
  }
}
