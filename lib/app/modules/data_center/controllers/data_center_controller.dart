import 'package:zhenhe/app/data/data_center_entity.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app_session.dart';

class DataCenterController extends GetxController {
  late DataCenterEntity entity = DataCenterEntity();
  @override
  void onInit() {
    super.onInit();
    requestData();
  }

  Future<void> requestData() async {
    try {
      Map<String, dynamic> resMap = await app.supabase.client
          .from('data_center')
          .select()
          .single();
      entity = DataCenterEntity.fromJson(resMap);
      int usersCount = await app.supabase.client
          .from('profiles_public')
          .count();
      entity.accounts = usersCount;
      update();
    } on PostgrestException catch (e) {
      logger.e(e.message);
    } catch (e) {
      logger.e(e.toString());
    }
  }
}
