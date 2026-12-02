import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'exedit_model.dart';

final exEditRaiEditorsProvider = Provider<ExEditRaiEditors>(
  (ref) => ExEditRaiEditors(),
);

/// Contains only mounted editors. Every request resolves the current editor
/// again so changes never target a project that has already been closed.
class ExEditRaiEditors {
  final _editors = <Object, ExEditRaiEditor? Function()>{};

  void register(Object owner, ExEditRaiEditor? Function() editor) =>
      _editors[owner] = editor;
  void unregister(Object owner) => _editors.remove(owner);

  ExEditRaiEditor? get current {
    for (final read in _editors.values.toList().reversed) {
      final editor = read();
      if (editor != null) return editor;
    }
    return null;
  }
}

class ExEditRaiEditor {
  const ExEditRaiEditor({
    required this.project,
    required this.selected,
    required this.at,
    required this.seek,
    required this.select,
    required this.update,
  });

  final ExEditProject project;
  final String? selected;
  final Duration at;
  final void Function(Duration) seek;
  final void Function(String) select;
  final void Function(ExEditProject) update;
}
