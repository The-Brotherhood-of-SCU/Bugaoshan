import 'dart:async';

import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/classroom/classroom_catalog_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('并发 ensure 只加载一次并广播 loaded', () async {
    var calls = 0;
    final completer = Completer<CatalogResult>();
    final service = ClassroomCatalogService(() {
      calls++;
      return completer.future;
    });
    addTearDown(service.dispose);

    final first = service.ensure();
    final second = service.ensure();
    expect(calls, 1);

    completer.complete((
      campuses: <ClassroomCampus>[
        ClassroomCampus(campusName: '江安', campusNumber: '03'),
      ],
      buildings: <ClassroomBuilding>[
        ClassroomBuilding(
          campusNumber: '03',
          teachingBuildingNumber: '301',
          teachingBuildingName: '一教A座',
        ),
      ],
    ));
    await Future.wait([first, second]);

    expect(service.state, ClassroomCatalogState.loaded);
    expect(service.catalog.value.loaded, isTrue);
    expect(service.buildingsForCampus('03'), hasLength(1));
    expect(service.catalog.value.campusForKeyword('江安')?.campusNumber, '03');
  });

  test('失败进入 error 并保留原始异常；refresh 成功可恢复', () async {
    var shouldFail = true;
    final service = ClassroomCatalogService(() async {
      if (shouldFail) throw StateError('boom');
      return (campuses: <ClassroomCampus>[], buildings: <ClassroomBuilding>[]);
    });
    addTearDown(service.dispose);

    await service.ensure();
    expect(service.state, ClassroomCatalogState.error);
    expect(service.lastError, isA<StateError>());

    shouldFail = false;
    await service.refresh();
    expect(service.state, ClassroomCatalogState.loaded);
    expect(service.lastError, isNull);
  });

  test('clear 重置目录与状态', () async {
    final service = ClassroomCatalogService(
      () async => (
        campuses: <ClassroomCampus>[
          ClassroomCampus(campusName: '江安', campusNumber: '03'),
        ],
        buildings: const <ClassroomBuilding>[],
      ),
    );
    addTearDown(service.dispose);
    await service.ensure();
    expect(service.state, ClassroomCatalogState.loaded);

    service.clear();
    expect(service.state, ClassroomCatalogState.idle);
    expect(service.campuses, isEmpty);
    expect(service.catalog.value.loaded, isFalse);
  });
}
