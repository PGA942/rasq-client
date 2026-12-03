import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The recording app uses its own router and has no device integrations.
final recordingModeProvider = Provider<bool>((_) => false);
