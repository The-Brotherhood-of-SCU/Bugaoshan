import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_api_service.dart';
import 'package:flutter/material.dart';

/// 目录条目只携带学校下发的名称和编号，不决定表单结构或办理方式。
typedef ServiceAppInfo = ({String appId, String title});

/// 仅在学校没有返回某个旧入口时，用本地名称展示「暂不可用」。
/// 已开放的事项全部按服务目录显示，不依赖这份列表。
Map<String, (String, IconData)> historicalServices(AppLocalizations l) => {
  ServiceApiService.leaveAppId: (
    l.serviceHallLeaveTitle,
    Icons.fact_check_outlined,
  ),
  ServiceApiService.returnReportAppId: (
    l.serviceHallReturnTitle,
    Icons.home_work_outlined,
  ),
  ServiceApiService.summerLeaveAppId: (
    l.serviceHallSummerLeaveTitle,
    Icons.beach_access_outlined,
  ),
  ServiceApiService.stayRegisterAppId: (
    l.serviceHallStayRegisterTitle,
    Icons.apartment_outlined,
  ),
};
