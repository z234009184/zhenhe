import 'package:get/get.dart';
import '../../../services/shortplay/shortplay_cache_service.dart';

enum ShortplayCacheFilter {
  all('全部'),
  active('进行中'),
  complete('已完成'),
  paused('已暂停'),
  failed('异常');

  const ShortplayCacheFilter(this.label);
  final String label;
}

class ShortplayCacheController extends GetxController {
  ShortplayCacheController(this.service);
  final ShortplayCacheService service;
  final operating = <String>{}.obs, selected = <String>{}.obs;
  final error = ''.obs, managing = false.obs;
  final filter = ShortplayCacheFilter.all.obs;
  Worker? _worker;
  @override
  void onInit() {
    super.onInit();
    _worker = ever(service.jobs, (_) {
      selected.removeWhere((id) => service.find(id) == null);
    });
  }

  @override
  void onReady() {
    super.onReady();
    perform('_refresh', service.validateFiles);
  }

  List<ShortplayCacheJob> get visibleJobs => service.jobs
      .where(
        (job) => switch (filter.value) {
          ShortplayCacheFilter.all => true,
          ShortplayCacheFilter.active => [
            ShortplayCacheState.queued,
            ShortplayCacheState.downloading,
            ShortplayCacheState.verifying,
            ShortplayCacheState.pausing,
          ].contains(job.state),
          ShortplayCacheFilter.complete =>
            job.state == ShortplayCacheState.complete,
          ShortplayCacheFilter.paused =>
            job.state == ShortplayCacheState.paused,
          ShortplayCacheFilter.failed =>
            job.state == ShortplayCacheState.failed ||
                job.state == ShortplayCacheState.invalid,
        },
      )
      .toList();
  void toggleManagement() {
    managing.toggle();
    selected.clear();
  }

  void selectFilter(ShortplayCacheFilter value) {
    filter.value = value;
    selected.clear();
  }

  void toggleSelection(String id) {
    if (!selected.add(id)) selected.remove(id);
  }

  void selectVisible() {
    final ids = visibleJobs.map((j) => j.id).toSet();
    if (selected.containsAll(ids)) {
      selected.removeAll(ids);
    } else {
      selected.addAll(ids);
    }
  }

  Future<void> pauseSelected() =>
      perform('_batch', () => service.pauseMany(selected.toList()));
  Future<void> continueSelected() => perform('_batch', () async {
    final jobs = [
      for (final id in selected)
        if (service.find(id) != null) service.find(id)!,
    ];
    await service.resumeMany(
      jobs
          .where((j) => j.state != ShortplayCacheState.invalid)
          .map((j) => j.id),
    );
    if (jobs.any((j) => j.state == ShortplayCacheState.invalid) && !isClosed) {
      error.value = '损坏文件请单独选择重新缓存';
    }
  });
  Future<void> deleteIds(List<String> ids) => perform('_batch', () async {
    final result = await service.removeMany(ids);
    if (isClosed) return;
    selected.removeAll(result.succeeded);
    if (result.errors.isNotEmpty) {
      error.value =
          '已删除${result.succeeded.length}集，${result.errors.length}集未能删除：${result.errors.values.first}';
    }
  });
  Future<void> perform(String id, Future<void> Function() action) async {
    if (operating.isNotEmpty || isClosed) return;
    operating.add(id);
    error.value = '';
    try {
      await action();
    } catch (e) {
      if (!isClosed) {
        error.value = e is ShortplayCacheException ? e.message : '缓存操作失败，请重试';
      }
    } finally {
      if (!isClosed) operating.remove(id);
    }
  }

  @override
  void onClose() {
    _worker?.dispose();
    super.onClose();
  }
}
