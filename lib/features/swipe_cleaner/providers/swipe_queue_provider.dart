import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/classification_rules.dart';
import '../../../core/database/app_database.dart';
import '../../../core/services/gallery_service.dart';
import '../../dashboard/providers/screenshot_list_provider.dart';

class SwipeSessionState {
  const SwipeSessionState({
    this.queuedForTrashIds = const [],
    this.keptCount = 0,
    this.snoozedCount = 0,
    this.isCommitting = false,
  });

  final List<String> queuedForTrashIds;
  final int keptCount;
  final int snoozedCount;
  final bool isCommitting;

  SwipeSessionState copyWith({
    List<String>? queuedForTrashIds,
    int? keptCount,
    int? snoozedCount,
    bool? isCommitting,
  }) {
    return SwipeSessionState(
      queuedForTrashIds: queuedForTrashIds ?? this.queuedForTrashIds,
      keptCount: keptCount ?? this.keptCount,
      snoozedCount: snoozedCount ?? this.snoozedCount,
      isCommitting: isCommitting ?? this.isCommitting,
    );
  }
}

final swipeSessionProvider = StateNotifierProvider.autoDispose<
    SwipeSessionController, SwipeSessionState>((ref) {
  return SwipeSessionController(
    database: ref.watch(appDatabaseProvider),
    galleryService: ref.watch(galleryServiceProvider),
  );
});

class SwipeSessionController extends StateNotifier<SwipeSessionState> {
  SwipeSessionController({
    required AppDatabase database,
    required GalleryService galleryService,
  })  : _db = database,
        _gallery = galleryService,
        super(const SwipeSessionState());

  final AppDatabase _db;
  final GalleryService _gallery;

  Future<void> queueTrash(String assetId) async {
    await _db.updateScreenshotStatus(assetId, ScreenshotStatus.trashQueued);
    if (state.queuedForTrashIds.contains(assetId)) return;
    state = state.copyWith(
      queuedForTrashIds: [...state.queuedForTrashIds, assetId],
    );
  }

  Future<void> keepForever(String assetId) async {
    await _db.updateScreenshotStatus(
      assetId,
      ScreenshotStatus.kept,
      clearExpiresAt: true,
    );
    state = state.copyWith(keptCount: state.keptCount + 1);
  }

  Future<void> snoozeSevenDays(String assetId) async {
    await _db.updateScreenshotStatus(
      assetId,
      ScreenshotStatus.pending,
      expiresAt: DateTime.now().add(const Duration(days: 7)),
    );
    state = state.copyWith(snoozedCount: state.snoozedCount + 1);
  }

  Future<List<String>> commitTrash() async {
    if (state.queuedForTrashIds.isEmpty) return [];
    state = state.copyWith(isCommitting: true);
    try {
      final trashed = await _gallery.moveToOsTrash(state.queuedForTrashIds);
      state = state.copyWith(queuedForTrashIds: const [], isCommitting: false);
      return trashed;
    } catch (_) {
      state = state.copyWith(isCommitting: false);
      rethrow;
    }
  }
}
