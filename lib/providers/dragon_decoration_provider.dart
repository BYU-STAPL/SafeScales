import 'package:flutter/material.dart';
import 'package:safe_scales/models/dragon_placement.dart';
import 'package:safe_scales/models/sticker_item_model.dart';
import 'package:safe_scales/services/dragon_decoration_service.dart';
import 'package:safe_scales/services/user_state_service.dart';

import '../services/course_service.dart';

class DragonDecorationProvider extends ChangeNotifier {
  final DragonDecorationService _service;
  final UserStateService _userStateService;

  // State Variables
  bool _isLoading = false;
  bool _isSaving = false;
  bool _isLoadingAccessories = false;
  bool _isLoadingEnvironments = false;
  String? _error;
  bool _isInitialized = false;

  // Decoration Data
  List<StickerItem> _placedStickers = [];
  String? _selectedStickerId;

  // Assets Data
  List<Item> _userItems = [];
  List<Item> _userEnvironments = [];

  // Current selections
  int _selectedEnvironmentIndex = 0;
  bool isNoEnvironmentSelected = true;
  String _currentDragonId = '';

  /// Chains decoration saves so overlapping read-modify-write calls cannot
  /// overwrite newer sticker state with a stale snapshot.
  Future<void> _saveChain = Future<void>.value();
  int _saveGeneration = 0;

  /// Saved dragon placement; null means the default (centered, scale 1).
  DragonPlacement? _dragonPlacement;
  Future<void> _placementSaveChain = Future<void>.value();

  DragonDecorationProvider({
    DragonDecorationService? service,
    UserStateService? userStateService,
  }) : _service = service ?? DragonDecorationService(),
       _userStateService = userStateService ?? UserStateService();

  // === GETTERS ===
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get isLoadingAccessories => _isLoadingAccessories;
  bool get isLoadingEnvironments => _isLoadingEnvironments;
  String? get error => _error;
  bool get isInitialized => _isInitialized;

  DragonPlacement? get dragonPlacement => _dragonPlacement;
  List<StickerItem> get placedStickers => _placedStickers;
  String? get selectedStickerId => _selectedStickerId;
  List<Item> get userItems => _userItems;
  List<Item> get userEnvironments => _userEnvironments;
  int get selectedEnvironmentIndex => _selectedEnvironmentIndex;
  String get currentDragonId => _currentDragonId;

  Item? getCurrentEnvironment() {
    if (isNoEnvironmentSelected ||
        _selectedEnvironmentIndex >= _userEnvironments.length) {
      return null;
    }

    return _userEnvironments[_selectedEnvironmentIndex];
  }

  // === UTILITY METHODS ===
  void _setLoading(bool loading) {
    if (_isLoading != loading) {
      _isLoading = loading;
      notifyListeners();
    }
  }

  void _setSaving(bool saving) {
    if (_isSaving != saving) {
      _isSaving = saving;
      notifyListeners();
    }
  }

  void _setLoadingAccessories(bool loading) {
    if (_isLoadingAccessories != loading) {
      _isLoadingAccessories = loading;
      notifyListeners();
    }
  }

  void _setLoadingEnvironments(bool loading) {
    if (_isLoadingEnvironments != loading) {
      _isLoadingEnvironments = loading;
      notifyListeners();
    }
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void _clearError() {
    if (_error != null) {
      _error = null;
      notifyListeners();
    }
  }

  void _clearData() {
    _placedStickers = [];
    _dragonPlacement = null;
    _selectedStickerId = null;
    _userItems = [];
    _userEnvironments = [];
    _selectedEnvironmentIndex = 0;
    _currentDragonId = '';
    _isInitialized = false;
    notifyListeners();
  }

  // === INITIALIZATION ===
  Future<void> initialize(
    String dragonId, {
    String? defaultItemId,
    String? defaultHabitatId,
    Offset defaultStickerPosition = Offset.zero,
  }) async {
    if (_isInitialized && _currentDragonId == dragonId) {
      return; // Already initialized for this dragon
    }

    _setLoading(true);
    _clearError();
    _currentDragonId = dragonId;

    try {
      await Future.wait([_loadUserAccessories(), _loadUserEnvironments()]);

      final hasSavedDecoration = await _loadDragonDecoration();
      final hasSavedEnvironment = await _loadCurrentDragonEnvironment();
      await _loadDragonPlacement();

      if (!hasSavedDecoration) {
        await _applyDefaultItem(defaultItemId, defaultStickerPosition);
      }
      if (!hasSavedEnvironment) {
        await _applyDefaultHabitat(defaultHabitatId);
      }
      _isInitialized = true;
    } catch (e) {
      _clearData();
      _setError('Failed to initialize dragon decoration: $e');
      debugPrint('❌ Error initializing dragon decoration: $e');
    } finally {
      _setLoading(false);
    }
  }

  // === LOAD DATA METHODS ===
  Future<void> _loadUserAccessories() async {
    final currentUser = _userStateService.currentUser;
    if (currentUser == null) {
      _setError('User not logged in');
      return;
    }

    _setLoadingAccessories(true);

    //TODO: How do I use my dependency injection with this?
    String? courseId = await CourseService().getUserCourseId(currentUser.id);
    if (courseId == null) {
      _clearData();
      _isInitialized = true;
      _setLoadingAccessories(false);
      return;
    }

    try {
      _userItems = await _service.getUserItems(currentUser.id, courseId);
    } catch (e) {
      debugPrint('❌ Error loading accessories: $e');
      _setError('Failed to load accessories: $e');
      _userItems = [];
    } finally {
      _setLoadingAccessories(false);
    }
  }

  Future<void> _loadUserEnvironments() async {
    final currentUser = _userStateService.currentUser;
    if (currentUser == null) {
      _setError('User not logged in');
      return;
    }

    _setLoadingEnvironments(true);

    String? courseId = await CourseService().getUserCourseId(currentUser.id);
    if (courseId == null) {
      _clearData();
      _isInitialized = true;
      _setLoadingAccessories(false);
      return;
    }

    try {
      _userEnvironments = await _service.getUserEnvironments(
        currentUser.id,
        courseId,
      );

      // If no environments, add default
      if (_userEnvironments.isEmpty) {
        _userEnvironments = [];
      }
    } catch (e) {
      debugPrint('❌ Error loading environments: $e');
      _setError('Failed to load environments: $e');
      _userEnvironments = [];
    } finally {
      _setLoadingEnvironments(false);
    }
  }

  Future<bool> _loadCurrentDragonEnvironment() async {
    final user = _userStateService.currentUser;
    if (user == null) return false;

    final selection = await _service.loadCurrentDragonEnvironment(
      user.id,
      _currentDragonId,
    );
    final environmentId = selection.environmentId;

    if (environmentId != null) {
      final selectedIndex = _userEnvironments.indexWhere(
        (environment) => environment.id == environmentId,
      );
      if (selectedIndex >= 0) {
        _selectedEnvironmentIndex = selectedIndex;
        isNoEnvironmentSelected = false;
      } else {
        _selectedEnvironmentIndex = 0;
        isNoEnvironmentSelected = true;
      }
    } else {
      _selectedEnvironmentIndex = 0;
      isNoEnvironmentSelected = true;
    }

    return selection.hasSavedSelection;
  }

  Future<void> _applyDefaultHabitat(String? defaultHabitatId) async {
    final normalizedId = defaultHabitatId?.trim();
    if (normalizedId == null ||
        normalizedId.isEmpty ||
        normalizedId.toLowerCase() == 'unknown') {
      return;
    }

    final index = _userEnvironments.indexWhere(
      (environment) =>
          environment.id == normalizedId ||
          environment.name.toLowerCase() == normalizedId.toLowerCase(),
    );
    if (index >= 0) {
      await saveEnvironmentSelection(
        _currentDragonId,
        _userEnvironments[index].id,
      );
    } else {
      debugPrint(
        'Configured habitat "$normalizedId" for dragon $_currentDragonId '
        'is not available to this user; leaving no habitat selected.',
      );
    }
  }

  Future<void> _applyDefaultItem(String? defaultItemId, Offset position) async {
    final normalizedId = defaultItemId?.trim();
    if (normalizedId == null ||
        normalizedId.isEmpty ||
        normalizedId.toLowerCase() == 'unknown') {
      return;
    }

    final itemIndex = _userItems.indexWhere(
      (item) =>
          item.id == normalizedId ||
          item.name.toLowerCase() == normalizedId.toLowerCase(),
    );
    if (itemIndex < 0) {
      debugPrint(
        'Configured item "$normalizedId" for dragon $_currentDragonId '
        'is not available to this user; leaving the dragon undecorated.',
      );
      return;
    }

    final item = _userItems[itemIndex];
    final sticker = _service.createSticker(item: item, position: position);
    _placedStickers = [sticker];
    notifyListeners();
    await _saveDecoration();
  }

  Future<void> saveEnvironmentSelection(
    String dragonId,
    String environmentId,
  ) async {
    try {
      final user = _userStateService.currentUser;
      if (user == null) return;

      await _service.saveEnvironmentSelection(user.id, environmentId, dragonId);

      if (environmentId != "") {
        for (int i = 0; i < _userEnvironments.length; i++) {
          if (environmentId == _userEnvironments[i].id) {
            _selectedEnvironmentIndex = i;
            isNoEnvironmentSelected = false;
            return;
          }
        }
      } else {
        isNoEnvironmentSelected = true;
        _selectedEnvironmentIndex = 0;
      }

      notifyListeners();
    } catch (e) {
      _setError('Failed to save environment selection: $e');
      print('❌ Error saving environment selection: $e');
    }
  }

  Future<bool> _loadDragonDecoration() async {
    final user = _userStateService.currentUser;
    if (user == null) return false;

    final result = await _service.loadDragonDecoration(
      userId: user.id,
      dragonId: _currentDragonId,
      userItems: _userItems,
    );
    _placedStickers = result.stickers;
    notifyListeners();
    return result.hasSavedSelection;
  }

  // === DRAGON PLACEMENT ===
  Future<void> _loadDragonPlacement() async {
    _dragonPlacement = null;
    final user = _userStateService.currentUser;
    if (user == null) return;
    _dragonPlacement = await _service.loadDragonPlacement(
      userId: user.id,
      dragonId: _currentDragonId,
    );
  }

  /// Update the in-memory placement during a gesture (no network call).
  void updateDragonPlacement(DragonPlacement placement) {
    if (_dragonPlacement == placement) return;
    _dragonPlacement = placement;
    notifyListeners();
  }

  /// Persist the current placement (call when a gesture ends).
  Future<void> persistDragonPlacement() => _saveDragonPlacement();

  /// Reset the dragon to the default placement and persist that.
  Future<void> resetDragonPlacement() async {
    _dragonPlacement = null;
    notifyListeners();
    await _saveDragonPlacement();
  }

  Future<void> _saveDragonPlacement() {
    final user = _userStateService.currentUser;
    final dragonId = _currentDragonId;
    if (user == null || dragonId.isEmpty) return Future<void>.value();
    final placement = _dragonPlacement;
    _placementSaveChain = _placementSaveChain.then((_) async {
      try {
        await _service.saveDragonPlacement(
          userId: user.id,
          dragonId: dragonId,
          placement: placement,
        );
      } catch (e) {
        debugPrint('Error saving dragon placement: $e');
      }
    });
    return _placementSaveChain;
  }

  // === STICKER MANAGEMENT ===
  Future<void> addSticker({
    required Item item,
    required Offset position,
    double size = 48.0,
    bool isBehindDragon = false,
  }) async {
    try {
      final newSticker = _service.createSticker(
        item: item,
        position: position,
        size: size,
        isBehindDragon: isBehindDragon,
      );

      _placedStickers.add(newSticker);
      notifyListeners();

      await _saveDecoration();
    } catch (e) {
      _setError('Failed to add sticker: $e');
    }
  }

  void updateStickerPosition({
    required String stickerId,
    required Offset newPosition,
    required Size containerSize,
  }) {
    try {
      final stickerIndex = _placedStickers.indexWhere((s) => s.id == stickerId);
      if (stickerIndex == -1) return;

      final sticker = _placedStickers[stickerIndex];
      final constrainedPosition = _service.constrainStickerPosition(
        newPosition: newPosition,
        containerSize: containerSize,
        stickerSize: sticker.size,
      );

      _placedStickers[stickerIndex] = StickerItem(
        id: sticker.id,
        imageUrl: sticker.imageUrl,
        name: sticker.name,
        accessoryId: sticker.accessoryId,
        position: constrainedPosition,
        size: sticker.size,
        isBehindDragon: sticker.isBehindDragon,
      );

      notifyListeners();
    } catch (e) {
      _setError('Failed to update sticker position: $e');
    }
  }

  void updateStickerSize(String stickerId, double newSize) {
    try {
      final stickerIndex = _placedStickers.indexWhere((s) => s.id == stickerId);
      if (stickerIndex == -1) return;

      final sticker = _placedStickers[stickerIndex];
      final constrainedSize = _service.constrainStickerSize(newSize);

      _placedStickers[stickerIndex] = StickerItem(
        id: sticker.id,
        imageUrl: sticker.imageUrl,
        name: sticker.name,
        accessoryId: sticker.accessoryId,
        position: sticker.position,
        size: constrainedSize,
        isBehindDragon: sticker.isBehindDragon,
      );

      notifyListeners();
    } catch (e) {
      _setError('Failed to update sticker size: $e');
    }
  }

  void selectSticker(String? stickerId) {
    if (_selectedStickerId != stickerId) {
      _selectedStickerId = stickerId;
      notifyListeners();
    }
  }

  void toggleStickerLayer(String stickerId) {
    try {
      final stickerIndex = _placedStickers.indexWhere((s) => s.id == stickerId);
      if (stickerIndex == -1) return;

      final sticker = _placedStickers[stickerIndex];
      _placedStickers[stickerIndex] = StickerItem(
        id: sticker.id,
        imageUrl: sticker.imageUrl,
        name: sticker.name,
        accessoryId: sticker.accessoryId,
        position: sticker.position,
        size: sticker.size,
        isBehindDragon: !sticker.isBehindDragon,
      );

      notifyListeners();
      _saveDecoration();
    } catch (e) {
      _setError('Failed to toggle sticker layer: $e');
    }
  }

  Future<void> removeSticker(String stickerId) async {
    try {
      _placedStickers.removeWhere((sticker) => sticker.id == stickerId);

      if (_selectedStickerId == stickerId) {
        _selectedStickerId = null;
      }

      notifyListeners();
      await _saveDecoration();
    } catch (e) {
      _setError('Failed to remove sticker: $e');
    }
  }

  Future<void> clearAllStickers() async {
    try {
      _placedStickers.clear();
      _selectedStickerId = null;
      notifyListeners();

      await _saveDecoration();
    } catch (e) {
      _setError('Failed to clear stickers: $e');
    }
  }

  // === ENVIRONMENT MANAGEMENT ===
  void selectEnvironment(int environmentIndex, bool isNoneSelected) {
    if (isNoneSelected) {
      isNoEnvironmentSelected = true;
      _selectedEnvironmentIndex = 0;
      notifyListeners();
      return;
    }

    if (environmentIndex >= 0 && environmentIndex < _userEnvironments.length) {
      _selectedEnvironmentIndex = environmentIndex;
      isNoEnvironmentSelected = false;
      notifyListeners();
      return;
    }
  }

  // === SAVE OPERATIONS ===

  /// Persist the current decoration layout (call after move/resize gestures).
  Future<void> persistDecoration() => _saveDecoration();

  Future<void> _saveDecoration() {
    final generation = ++_saveGeneration;
    final stickersSnapshot = List<StickerItem>.from(_placedStickers);
    final dragonId = _currentDragonId;

    _saveChain = _saveChain.then((_) async {
      // Skip superseded saves; only the latest snapshot needs to hit the DB.
      if (generation != _saveGeneration) return;

      final user = _userStateService.currentUser;
      if (user == null || dragonId.isEmpty) return;

      _setSaving(true);
      _clearError();

      try {
        final success = await _service.saveDragonDecoration(
          userId: user.id,
          dragonId: dragonId,
          stickers: stickersSnapshot,
        );

        if (!success) {
          _setError('Failed to save decoration');
        }
      } catch (e) {
        _setError('Error saving decoration: $e');
      } finally {
        if (generation == _saveGeneration) {
          _setSaving(false);
        }
      }
    }).catchError((Object e) {
      _setError('Error saving decoration: $e');
      if (generation == _saveGeneration) {
        _setSaving(false);
      }
    });

    return _saveChain;
  }

  // === UTILITY METHODS FOR UI ===
  Offset calculateDropPosition({
    required Offset screenOffset,
    required Size dragonSize,
    required Size environmentSize,
    required Size screenSize,
    required Offset dragonPosition,
    double stickerSize = 48.0,
  }) {
    return _service.calculateDropPosition(
      screenOffset: screenOffset,
      dragonSize: dragonSize,
      environmentSize: environmentSize,
      screenSize: screenSize,
      dragonPosition: dragonPosition,
      stickerSize: stickerSize,
    );
  }

  /// Refresh all data for the current dragon
  Future<void> refresh() async {
    if (_currentDragonId.isNotEmpty) {
      _isInitialized = false;
      await initialize(_currentDragonId);
    }
  }
}
