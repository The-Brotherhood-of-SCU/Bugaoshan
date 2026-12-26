part of 'service_field_widgets.dart';

/// dXImage 选取图片，dFile 使用系统文件选择器。仅提交时上传。
class ServiceFileField extends StatelessWidget {
  final ServiceFormPlugin plugin;
  final List<File> files;
  final bool isRequired;
  final String hint;
  final String addLabel;
  final ValueChanged<List<File>> onChanged;

  const ServiceFileField({
    super.key,
    required this.plugin,
    required this.files,
    required this.isRequired,
    required this.hint,
    required this.addLabel,
    required this.onChanged,
  });

  static const String _tag = 'ServiceFileField';

  Future<void> _pick(BuildContext context) async {
    if (files.length >= plugin.maxCount) return;
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final String? path;
      if (plugin.isImageUpload) {
        final picked = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: plugin.imageWidth,
        );
        path = picked?.path;
      } else {
        final picked = await PlatformAdapter.instance.pickFiles(
          allowedExtensions: plugin.imageExtensions,
        );
        path = picked.firstOrNull?.path;
      }
      if (path == null || !context.mounted) return;
      final file = File(path);
      final length = await file.length();
      if (!context.mounted) return;
      if (!plugin.acceptsImage(file.uri.pathSegments.last, length)) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.serviceFormFileInvalid(hint))),
        );
        return;
      }
      onChanged([...files, file]);
    } catch (e, stack) {
      AppLog.e(_tag, '选择附件失败', error: e.runtimeType, stackTrace: stack);
      if (context.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.operationFailed)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return CardSection(
      title: plugin.label,
      requiredMark: isRequired,
      icon: Icon(iconForServiceFieldType(plugin.type)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (files.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                hint,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < files.length; i++) _thumb(i, context),
                if (files.length < plugin.maxCount) _addTile(context),
              ],
            ),
          if (files.isEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _pick(context),
                icon: Icon(
                  plugin.isImageUpload
                      ? Icons.add_photo_alternate_outlined
                      : Icons.attach_file,
                  size: 18,
                ),
                label: Text(addLabel),
              ),
            ),
        ],
      ),
    );
  }

  Widget _thumb(int index, BuildContext context) {
    if (!plugin.isImageUpload) {
      return InputChip(
        label: Text(
          files[index].uri.pathSegments.last,
          overflow: TextOverflow.ellipsis,
        ),
        onDeleted: () => onChanged([...files]..removeAt(index)),
      );
    }
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppShapes.small),
          child: Image.file(
            files[index],
            width: 72,
            height: 72,
            fit: BoxFit.cover,
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: InkWell(
            onTap: () {
              final next = [...files]..removeAt(index);
              onChanged(next);
            },
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(2),
              child: const Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _addTile(BuildContext context) {
    return InkWell(
      onTap: () => _pick(context),
      borderRadius: BorderRadius.circular(AppShapes.small),
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(AppShapes.small),
        ),
        child: Icon(
          Icons.add,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
