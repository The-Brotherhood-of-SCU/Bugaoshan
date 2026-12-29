import 'dart:async';

import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/models/student_type.dart';
import 'package:bugaoshan/pages/campus/service_hall/my_applications_page.dart';
import 'package:bugaoshan/pages/campus/service_hall/service_form_page.dart';
import 'package:bugaoshan/pages/campus_page/list_card.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:bugaoshan/scu_backend/service_hall/service_api_service.dart';
import 'package:bugaoshan/utils/app_log.dart';
import 'package:bugaoshan/utils/system_insets.dart';
import 'package:bugaoshan/widgets/common/login_required_widget.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';
import 'package:bugaoshan/widgets/common/section_title.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';
import 'package:flutter/material.dart';

/// 目录仅在登录期间保留，“我的申请”不依赖目录加载结果。
class ServiceHallPage extends StatelessWidget {
  const ServiceHallPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = getIt<ScuAuthProvider>();
    final studentType = getIt<AppConfigProvider>().studentType;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.serviceHallTitle)),
      body: ListenableBuilder(
        listenable: Listenable.merge([auth, studentType]),
        builder: (context, _) => auth.isLoggedIn
            ? _ServiceList(
                key: ValueKey(studentType.value),
                studentType: studentType.value,
              )
            : const LoginRequiredWidget(),
      ),
    );
  }
}

class _ServiceList extends StatefulWidget {
  const _ServiceList({super.key, required this.studentType});

  final StudentType studentType;

  @override
  State<_ServiceList> createState() => _ServiceListState();
}

class _ServiceListState extends State<_ServiceList> {
  static const String _tag = 'ServiceHallPage';
  List<ServiceAppInfo>? _catalog;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final forms = await getIt<ServiceApiService>().fetchFormCatalog(
        studentType: widget.studentType,
      );
      if (mounted) _catalog = forms;
    } catch (e, stackTrace) {
      AppLog.e(_tag, '加载办事大厅目录失败', error: e, stackTrace: stackTrace);
      _catalog = null;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // 进入表单后接口也可能明确告知事项刚刚停用。仅更新当前目录，
  // 下次刷新以新响应为准；旧页面的迟到回调不覆盖更新后的目录。
  void _openForm(ServiceAppInfo app) {
    final current = _catalog;
    void markDisabled() {
      if (!mounted || current == null || !identical(current, _catalog)) {
        return;
      }
      setState(() {
        _catalog = [
          for (final item in current)
            if (item.appId == app.appId)
              (appId: item.appId, title: item.title, available: false)
            else
              item,
        ];
      });
    }

    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => ServiceFormPage(app: app, onDisabled: markDisabled),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final apps = _catalog?.where((app) => app.available);
    final unavailable =
        _catalog?.where((app) => !app.available) ?? const <ServiceAppInfo>[];
    final chevron = Icon(
      Icons.chevron_right,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
        children: [
          if (_loading && apps == null)
            const LinearProgressIndicator()
          else if (apps == null)
            RetryableErrorWidget(
              errorType: LoadErrorType.loadFailed,
              onRetry: _refresh,
            )
          else if (apps.isEmpty)
            Text(l10n.serviceHallNoForms)
          else
            for (final app in apps) ...[
              CampusListCard(
                icon: Icons.assignment_outlined,
                title: app.title,
                trailing: chevron,
                onTap: () => _openForm(app),
              ),
              const SizedBox(height: 12),
            ],
          if (apps == null || apps.isEmpty) const SizedBox(height: 12),
          CampusListCard(
            icon: Icons.inbox_outlined,
            title: l10n.serviceHallMyAppsTitle,
            desc: l10n.serviceHallMyAppsDesc,
            trailing: chevron,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const MyApplicationsPage()),
            ),
          ),
          if (unavailable.isNotEmpty) ...[
            const SizedBox(height: 24),
            Semantics(
              header: true,
              child: SectionTitle(title: l10n.serviceHallUnavailable),
            ),
            StyledCard(
              child: Column(
                children: [
                  for (final app in unavailable)
                    ListTile(
                      enabled: false,
                      leading: const Icon(Icons.assignment_outlined),
                      title: Text(app.title),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
