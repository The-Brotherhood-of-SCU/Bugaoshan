part of 'service_form_page.dart';

/// 在打开选择器时读取学校字典。只允许选取当前插件未排除的条目。
class _ServiceCountryField extends StatefulWidget {
  const _ServiceCountryField({
    required this.plugin,
    required this.value,
    required this.isRequired,
    required this.onChanged,
  });

  final ServiceFormPlugin plugin;
  final ServiceCountry? value;
  final bool isRequired;
  final ValueChanged<ServiceCountry> onChanged;

  @override
  State<_ServiceCountryField> createState() => _ServiceCountryFieldState();
}

class _ServiceCountryFieldState extends State<_ServiceCountryField> {
  static const String _tag = 'ServiceCountryField';
  bool _loading = false;
  List<ServiceCountry>? _countries;

  Future<void> _pick() async {
    setState(() => _loading = true);
    try {
      _countries ??= await getIt<ServiceApiService>().fetchCountries();
      if (!mounted) return;
      final options = _countries!.where(widget.plugin.allowsCountry).toList();
      final country = await showSearch<ServiceCountry?>(
        context: context,
        delegate: _CountrySearch(options, widget.value, widget.plugin.label),
      );
      if (mounted && country != null) widget.onChanged(country);
    } catch (e, stack) {
      AppLog.e(_tag, '读取国家和地区列表失败', error: e, stackTrace: stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.loadFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => CardSection(
    title: widget.plugin.label,
    icon: const Icon(Icons.public),
    requiredMark: widget.isRequired,
    child: ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        widget.value?.name ??
            AppLocalizations.of(context)!.serviceFormSelectHint,
      ),
      trailing: _loading
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.arrow_drop_down),
      onTap: _loading ? null : _pick,
    ),
  );
}

class _CountrySearch extends SearchDelegate<ServiceCountry?> {
  _CountrySearch(this.options, this.value, String label)
    : super(searchFieldLabel: label);
  final List<ServiceCountry> options;
  final ServiceCountry? value;

  @override
  List<Widget> buildActions(BuildContext context) => [
    if (query.isNotEmpty)
      IconButton(icon: const Icon(Icons.clear), onPressed: () => query = ''),
  ];

  @override
  Widget buildLeading(BuildContext context) =>
      BackButton(onPressed: () => close(context, null));

  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);

  @override
  Widget buildSuggestions(BuildContext context) {
    final matches = options
        .where((e) => e.name.contains(query.trim()))
        .toList();
    if (matches.isEmpty) {
      return Center(child: Text(AppLocalizations.of(context)!.noData));
    }
    return ListView.builder(
      itemCount: matches.length,
      itemBuilder: (context, i) => ListTile(
        title: Text(matches[i].name),
        selected: matches[i].id == value?.id,
        onTap: () => close(context, matches[i]),
      ),
    );
  }
}
