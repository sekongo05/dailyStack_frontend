// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/storage/local_database.dart';
import 'sync_service.dart';

class OfflineSyncState {
  final bool isOnline;
  final bool isSyncing;
  final int pendingCount;
  final String? lastSyncTimestamp;

  const OfflineSyncState({
    this.isOnline = true,
    this.isSyncing = false,
    this.pendingCount = 0,
    this.lastSyncTimestamp,
  });

  OfflineSyncState copyWith({
    bool? isOnline,
    bool? isSyncing,
    int? pendingCount,
    String? lastSyncTimestamp,
  }) {
    return OfflineSyncState(
      isOnline: isOnline ?? this.isOnline,
      isSyncing: isSyncing ?? this.isSyncing,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncTimestamp: lastSyncTimestamp ?? this.lastSyncTimestamp,
    );
  }
}

class OfflineSyncNotifier extends StateNotifier<OfflineSyncState> {
  final LocalDatabase _localDb;
  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  OfflineSyncNotifier({
    SyncService? syncService,
    required LocalDatabase localDb,
    Connectivity? connectivity,
  })  : _localDb = localDb,
        _connectivity = connectivity ?? Connectivity(),
        super(const OfflineSyncState()) {
    _init();
  }

  Future<void> _init() async {
    try {
      final results = await _connectivity.checkConnectivity();
      final online = _hasConnection(results);

      // Mode cache de lecture uniquement : purge d'éventuelles anciennes files.
      final pending = await _localDb.getPendingActions();
      if (pending.isNotEmpty) {
        await _localDb.clearPendingActions(pending.map((e) => e.id).toList());
      }

      state = state.copyWith(
        isOnline: online,
        pendingCount: 0,
      );

      _subscription = _connectivity.onConnectivityChanged.listen((results) {
        final nowOnline = _hasConnection(results);
        state = state.copyWith(isOnline: nowOnline);
      });
    } catch (_) {
      // En environnement de test sans plugin natif connectivity/sqflite
    }
  }

  bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  Future<void> queueProgress({
    required int lessonId,
    required int lastReadSectionIndex,
    required double scrollOffsetRatio,
    required String status,
  }) async {
    await _localDb.enqueueSyncAction('progress', {
      'lessonId': lessonId,
      'lastReadSectionIndex': lastReadSectionIndex,
      'scrollOffsetRatio': scrollOffsetRatio,
      'status': status,
      'clientTimestamp': DateTime.now().toIso8601String(),
    });
    final pending = await _localDb.getPendingCount();
    state = state.copyWith(pendingCount: pending);
  }

  Future<void> queueAttempt({
    required int exerciseId,
    int? selectedOptionId,
    List<int>? orderedOptionIds,
    String? submittedText,
    int? confidenceLevel,
  }) async {
    await _localDb.enqueueSyncAction('attempt', {
      'exerciseId': exerciseId,
      'selectedOptionId': ?selectedOptionId,
      'orderedOptionIds': ?orderedOptionIds,
      'submittedText': ?submittedText,
      'confidenceLevel': ?confidenceLevel,
      'clientTimestamp': DateTime.now().toIso8601String(),
    });
    final pending = await _localDb.getPendingCount();
    state = state.copyWith(pendingCount: pending);
  }

  Future<void> queueBookmark({
    required int newsId,
    required bool bookmarked,
  }) async {
    await _localDb.enqueueSyncAction('bookmark', {
      'newsId': newsId,
      'bookmarked': bookmarked,
      'clientTimestamp': DateTime.now().toIso8601String(),
    });
    final pending = await _localDb.getPendingCount();
    state = state.copyWith(pendingCount: pending);
  }

  Future<void> syncNow() async {}

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

