import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app_session.dart';
import '../../../data/contribute_entity.dart';

class ThanksController extends GetxController with StateMixin<List<ContributeEntity>> {
  List<ContributeEntity> dataList = [];

  @override
  void onInit() {
    super.onInit();
    requestData();
  }
  Future<void> requestData() async {
    change(dataList, status: RxStatus.loading());
    try {
      final listMap = await app.supabase.client.from('contribute').select().eq('flag', 0);
      dataList = listMap.map((e) => ContributeEntity.fromJson(Map<String, dynamic>.from(e))).toList();
      if (dataList.isNotEmpty) {
        change(dataList, status: RxStatus.success());
      } else {
        change(dataList, status: RxStatus.empty());
      }
    } on PostgrestException catch (e) {
      ToastUtil.show(e.message);
      change(dataList, status: RxStatus.error());
    } catch (e) {
      print(e.toString());
      change(dataList, status: RxStatus.error());
    }
}



}
