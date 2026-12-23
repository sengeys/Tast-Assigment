import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../core/input_styles.dart'
    show AppInputFocusGlow, appInputDecoration, appInputTextStyle;

class AppDropdownMenuNotification extends Notification {
  const AppDropdownMenuNotification(this.isOpen);

  final bool isOpen;
}

class AppDropdownButtonFormField<T> extends StatefulWidget {
  const AppDropdownButtonFormField({
    required this.items,
    required this.onChanged,
    this.initialValue,
    this.hint,
    this.decoration,
    this.isExpanded = true,
    this.menuPadding = const EdgeInsets.all(8),
    this.searchable = false,
    this.searchLabel,
    this.onCreateItem,
    super.key,
  })  : assert(!searchable || searchLabel != null),
        assert(onCreateItem == null || searchable);

  final List<DropdownMenuItem<T>> items;
  final T? initialValue;
  final Widget? hint;
  final InputDecoration? decoration;
  final bool isExpanded;
  final EdgeInsetsGeometry menuPadding;
  final bool searchable;
  final String Function(T?)? searchLabel;
  final Future<T?> Function(String)? onCreateItem;
  final ValueChanged<T?>? onChanged;

  @override
  State<AppDropdownButtonFormField<T>> createState() =>
      _AppDropdownButtonFormFieldState<T>();
}

class _AppDropdownButtonFormFieldState<T>
    extends State<AppDropdownButtonFormField<T>>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  static const _appBarGap = 16.0;
  static const _initialKeyboardWait = Duration(milliseconds: 260);
  static const _keyboardSettleDelay = Duration(milliseconds: 120);

  final MenuController _menuController = MenuController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final GlobalKey _fieldKey = GlobalKey();
  final GlobalKey _selectedMenuItemKey = GlobalKey();
  late final AnimationController _keyboardWaitController = AnimationController(
    vsync: this,
    duration: _initialKeyboardWait,
  )..addStatusListener(_handleKeyboardWaitStatusChanged);
  late final AnimationController _menuDropController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  )..addStatusListener(_handleMenuDropStatusChanged);
  late final CurvedAnimation _menuDropAnimation = CurvedAnimation(
    parent: _menuDropController,
    curve: Curves.easeOutCubic,
  );
  Timer? _keyboardScrollTimer;
  Completer<void>? _keyboardWaitCompleter;
  double _lastViewInsetsBottom = 0;
  late T? _selectedValue = widget.initialValue;
  bool _focused = false;
  bool _creatingItem = false;
  bool _openingMenu = false;
  bool _menuRequestedOpen = false;
  bool _notifiedMenuOpen = false;
  String _filterQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.searchable) {
      _setSearchText(_labelForValue(_selectedValue) ?? '');
      _searchFocusNode.addListener(_handleSearchFocusChange);
    }
  }

  Future<void> _scrollSelectedItemIntoView() async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !_menuController.isOpen) return;
    final selectedContext = _selectedMenuItemKey.currentContext;
    if (selectedContext == null || !selectedContext.mounted) return;
    await Scrollable.ensureVisible(
      selectedContext,
      alignment: 0.5,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancelKeyboardWait();
    _keyboardWaitController.dispose();
    _menuDropAnimation.dispose();
    _menuDropController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(AppDropdownButtonFormField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialValue != oldWidget.initialValue) {
      _selectedValue = widget.initialValue;
      if (widget.searchable) {
        _setSearchText(_labelForValue(_selectedValue) ?? '');
        _filterQuery = '';
      }
    }
  }

  String? _labelForValue(T? value) {
    for (final item in widget.items) {
      if (item.value == value) return widget.searchLabel!(item.value);
    }
    return null;
  }

  void _setSearchText(String value) {
    _searchController.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  double _currentViewInsetsBottom() {
    final view = View.maybeOf(context);
    if (view == null) return 0;
    return view.viewInsets.bottom / view.devicePixelRatio;
  }

  void _handleKeyboardWaitStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    final completer = _keyboardWaitCompleter;
    _keyboardWaitCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  void _cancelKeyboardWait() {
    _keyboardScrollTimer?.cancel();
    _keyboardScrollTimer = null;
    _keyboardWaitController.stop();
    final completer = _keyboardWaitCompleter;
    _keyboardWaitCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  void _notifyMenuOpen(bool isOpen) {
    if (!mounted || _notifiedMenuOpen == isOpen) return;
    _notifiedMenuOpen = isOpen;
    AppDropdownMenuNotification(isOpen).dispatch(context);
  }

  void _closeMenuAndUnfocus() {
    _menuRequestedOpen = false;
    _cancelKeyboardWait();
    _menuController.close();
    _notifyMenuOpen(false);
    if (widget.searchable) {
      _searchFocusNode.unfocus();
    }
  }

  bool get _canContinueOpening =>
      mounted &&
      _menuRequestedOpen &&
      (!widget.searchable || _searchFocusNode.hasFocus);

  Future<void> _waitForKeyboardToSettle() async {
    _cancelKeyboardWait();
    final completer = Completer<void>();
    _keyboardWaitCompleter = completer;
    final initialBottom = _currentViewInsetsBottom();
    _lastViewInsetsBottom = initialBottom;
    _keyboardWaitController.duration =
        initialBottom > 0 ? _keyboardSettleDelay : _initialKeyboardWait;
    unawaited(_keyboardWaitController.forward(from: 0));
    await completer.future;
  }

  void _handleMenuDropStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        mounted &&
        _menuController.isOpen &&
        _filterQuery.isEmpty) {
      unawaited(_scrollSelectedItemIntoView());
    }
  }

  void _handleSearchFocusChange() {
    if (!mounted) return;
    final focused = _searchFocusNode.hasFocus;
    setState(() {
      _focused = focused;
      if (focused) {
        _filterQuery = '';
      }
    });
    if (focused && widget.onChanged != null) {
      unawaited(_openMenu());
    }
    if (!focused) {
      _menuRequestedOpen = false;
      _cancelKeyboardWait();
      if (!_menuController.isOpen) {
        _notifyMenuOpen(false);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _searchFocusNode.hasFocus || _menuController.isOpen) {
          return;
        }
        final selectedLabel = _labelForValue(_selectedValue);
        if (selectedLabel != null) _setSearchText(selectedLabel);
        _filterQuery = '';
      });
    }
  }

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    if (!_searchFocusNode.hasFocus && !_menuRequestedOpen) return;
    final currentBottom = _currentViewInsetsBottom();
    final completer = _keyboardWaitCompleter;
    if (completer != null && !completer.isCompleted) {
      if ((currentBottom - _lastViewInsetsBottom).abs() > 0.5) {
        _lastViewInsetsBottom = currentBottom;
        _keyboardWaitController.duration = _keyboardSettleDelay;
        unawaited(_keyboardWaitController.forward(from: 0));
      }
      return;
    }
    if (!_searchFocusNode.hasFocus) return;
    _lastViewInsetsBottom = currentBottom;
    _keyboardScrollTimer?.cancel();
    _keyboardScrollTimer = Timer(_keyboardSettleDelay, () {
      if (mounted && _searchFocusNode.hasFocus) {
        unawaited(_scrollFieldToTop());
      }
    });
  }

  Future<void> _scrollFieldToTop() async {
    final fieldContext = _fieldKey.currentContext;
    if (fieldContext == null) return;
    final renderObject = fieldContext.findRenderObject();
    final viewport = renderObject == null
        ? null
        : RenderAbstractViewport.maybeOf(renderObject);
    final scrollable = Scrollable.maybeOf(fieldContext);
    if (renderObject != null && viewport != null && scrollable != null) {
      final position = scrollable.position;
      final targetOffset =
          (viewport.getOffsetToReveal(renderObject, 0).offset - _appBarGap)
              .clamp(position.minScrollExtent, position.maxScrollExtent)
              .toDouble();
      if ((position.pixels - targetOffset).abs() > 0.5) {
        await position.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
        );
      }
    }
    if (!mounted) return;
    setState(() {}); // Recalculate available menu height after scrolling.
    await WidgetsBinding.instance.endOfFrame;
    if (!_canContinueOpening) return;
    if (!_menuController.isOpen) {
      _menuController.open();
    }
  }

  Future<void> _openMenu() async {
    if (widget.onChanged == null || _openingMenu || _menuController.isOpen) {
      return;
    }
    _menuRequestedOpen = true;
    _notifyMenuOpen(true);
    if (widget.searchable) {
      setState(() => _filterQuery = '');
    } else {
      FocusManager.instance.primaryFocus?.unfocus();
    }
    _openingMenu = true;
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!_canContinueOpening) return;
      if (widget.searchable || _currentViewInsetsBottom() > 0) {
        await _waitForKeyboardToSettle();
      }
      if (!_canContinueOpening) return;
      await _scrollFieldToTop();
    } finally {
      _openingMenu = false;
      if (mounted && !_menuController.isOpen && !_menuRequestedOpen) {
        _notifyMenuOpen(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final menuWidth =
            constraints.hasBoundedWidth ? constraints.maxWidth : null;
        final decoration = widget.decoration ?? const InputDecoration();
        final effectiveDecoration = appInputDecoration(
          decoration,
        ).applyDefaults(InputDecorationTheme.of(context));
        final effectiveHint = widget.hint ??
            (effectiveDecoration.hintText == null
                ? null
                : Text(effectiveDecoration.hintText!));
        final searchHint = widget.hint is Text
            ? (widget.hint! as Text).data
            : effectiveDecoration.hintText;
        final searchDecoration = effectiveDecoration.copyWith(
          hintText: searchHint,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        );
        final inputDecoration = (effectiveDecoration.hintText == null
                ? effectiveDecoration
                : effectiveDecoration.copyWith(hintText: ''))
            .copyWith(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          suffixIcon: Padding(
            padding: const EdgeInsets.only(
              right: 8,
            ),
            child: Icon(
              Icons.arrow_drop_down,
              color: Theme.of(context).iconTheme.color,
            ),
          ),
          suffixIconConstraints: const BoxConstraints(
            minWidth: 24,
            minHeight: 24,
          ),
        );
        final menuPadding = widget.menuPadding.resolve(
          Directionality.of(context),
        );
        final menuItemWidth = menuWidth == null
            ? null
            : (menuWidth - menuPadding.horizontal)
                .clamp(0.0, double.infinity)
                .toDouble();
        final mediaQuery = MediaQuery.of(context);
        final fieldRenderObject = _fieldKey.currentContext?.findRenderObject();
        final hasFieldBox =
            fieldRenderObject is RenderBox && fieldRenderObject.hasSize;
        final fieldBottom = hasFieldBox
            ? fieldRenderObject.localToGlobal(Offset.zero).dy +
                fieldRenderObject.size.height
            : 0.0;
        final viewport = fieldRenderObject == null
            ? null
            : RenderAbstractViewport.maybeOf(fieldRenderObject);
        final viewportRenderBox =
            viewport is RenderBox ? viewport as RenderBox : null;
        final overlayBottom = mediaQuery.size.height -
            math.max(mediaQuery.viewInsets.bottom, mediaQuery.padding.bottom);
        final viewportBottom =
            viewportRenderBox != null && viewportRenderBox.hasSize
                ? viewportRenderBox.localToGlobal(Offset.zero).dy +
                    viewportRenderBox.size.height
                : overlayBottom;
        final visibleBottom = math.min(viewportBottom, overlayBottom);
        final maximumMenuHeight = hasFieldBox
            ? (visibleBottom - fieldBottom - 8).clamp(0.0, 320.0).toDouble()
            : 320.0;
        final searchQuery = _filterQuery.trim();
        final normalizedQuery = searchQuery.toLowerCase();
        final visibleItems = !widget.searchable || normalizedQuery.isEmpty
            ? widget.items
            : widget.items
                .where(
                  (item) => widget.searchLabel!(item.value)
                      .toLowerCase()
                      .contains(normalizedQuery),
                )
                .toList();
        final hasExactMatch = widget.searchable &&
            widget.items.any(
              (item) =>
                  widget.searchLabel!(item.value).trim().toLowerCase() ==
                  normalizedQuery,
            );
        final canCreateItem = searchQuery.isNotEmpty &&
            widget.onCreateItem != null &&
            !hasExactMatch;
        final menuChildren = [
          if (canCreateItem)
            TextFieldTapRegion(
              child: SizedBox(
                width: menuItemWidth,
                height: 52,
                child: MenuItemButton(
                  style: MenuItemButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: appInputTextStyle,
                  ),
                  onPressed:
                      _creatingItem ? null : () => _createItem(searchQuery),
                  child: Row(
                    children: [
                      const Icon(Icons.add, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'បន្ថែម "$searchQuery"',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (_creatingItem)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          if (visibleItems.isEmpty && !canCreateItem)
            SizedBox(
              width: menuItemWidth,
              height: 52,
              child: const Center(child: Text('រកមិនឃើញ')),
            ),
          for (final item in visibleItems)
            TextFieldTapRegion(
              child: _buildMenuItem(
                context,
                item,
                width: menuItemWidth,
              ),
            ),
        ];
        Widget? selectedItem;
        for (final item in widget.items) {
          if (item.value == _selectedValue) {
            selectedItem = item.child;
            break;
          }
        }
        final targetMenuHeight = math.min(
          maximumMenuHeight,
          menuChildren.length * 52.0 + menuPadding.vertical + 1.0,
        );
        final anchorTrigger = widget.searchable
            ? SizedBox(
                key: _fieldKey,
                child: TextFieldTapRegion(
                  consumeOutsideTaps: _searchFocusNode.hasFocus,
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    readOnly: widget.onChanged == null,
                    style: appInputTextStyle,
                    decoration: searchDecoration,
                    onTap: _openMenu,
                    onTapOutside: (_) => _closeMenuAndUnfocus(),
                    onChanged: (value) {
                      setState(() => _filterQuery = value.trim());
                      if (!_menuController.isOpen && !_openingMenu) {
                        unawaited(_openMenu());
                      }
                    },
                  ),
                ),
              )
            : InkWell(
                key: _fieldKey,
                borderRadius: BorderRadius.circular(10),
                onFocusChange: (focused) {
                  if (_focused != focused) setState(() => _focused = focused);
                },
                onTap: widget.onChanged == null
                    ? null
                    : () {
                        if (_menuController.isOpen) {
                          _closeMenuAndUnfocus();
                        } else {
                          unawaited(_openMenu());
                        }
                      },
                child: InputDecorator(
                  decoration: inputDecoration,
                  isEmpty: selectedItem == null && effectiveHint == null,
                  isFocused: _focused || _menuController.isOpen,
                  child: Row(
                    mainAxisSize:
                        widget.isExpanded ? MainAxisSize.max : MainAxisSize.min,
                    children: [
                      Flexible(
                        child: DefaultTextStyle(
                          style: appInputTextStyle,
                          child: selectedItem ??
                              effectiveHint ??
                              const SizedBox.shrink(),
                        ),
                      ),
                    ],
                  ),
                ),
              );
        return AppInputFocusGlow(
          child: AnimatedBuilder(
            animation: _menuDropAnimation,
            child: anchorTrigger,
            builder: (context, child) {
              final animatedMaxHeight =
                  _menuController.isOpen && targetMenuHeight > 0
                      ? (targetMenuHeight * _menuDropAnimation.value)
                          .clamp(1.0, targetMenuHeight)
                          .toDouble()
                      : targetMenuHeight;
              return MenuAnchor(
                controller: _menuController,
                clipBehavior: Clip.antiAlias,
                crossAxisUnconstrained: false,
                onOpen: () => unawaited(_menuDropController.forward(from: 0)),
                onClose: () {
                  _menuDropController.stop();
                  _menuDropController.value = 0;
                  _menuRequestedOpen = false;
                  _notifyMenuOpen(false);
                },
                style: MenuStyle(
                  backgroundColor: WidgetStatePropertyAll(Colors.white),
                  padding: WidgetStatePropertyAll(widget.menuPadding),
                  shape: WidgetStatePropertyAll(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  maximumSize: WidgetStatePropertyAll(
                    Size(double.infinity, animatedMaxHeight),
                  ),
                  fixedSize: menuWidth == null
                      ? null
                      : WidgetStatePropertyAll(
                          Size(menuWidth, double.infinity),
                        ),
                ),
                menuChildren: menuChildren,
                builder: (context, controller, _) => child!,
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildMenuItem(
    BuildContext context,
    DropdownMenuItem<T> item, {
    required double? width,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final isSelected = item.value == _selectedValue;
    return SizedBox(
      key: item.key,
      child: SizedBox(
        key: isSelected ? _selectedMenuItemKey : null,
        width: width,
        height: 52,
        child: MenuItemButton(
          style: MenuItemButton.styleFrom(
            backgroundColor:
                isSelected ? colorScheme.primary.withValues(alpha: 0.08) : null,
            textStyle: appInputTextStyle,
            minimumSize: const Size(0, 52),
            padding: EdgeInsets.symmetric(
              horizontal: 12,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: widget.onChanged == null || !item.enabled
              ? null
              : () {
                  item.onTap?.call();
                  if (!mounted) return;
                  setState(() {
                    _selectedValue = item.value;
                    _filterQuery = '';
                    if (widget.searchable) {
                      _setSearchText(widget.searchLabel!(item.value));
                    }
                  });
                  _closeMenuAndUnfocus();
                  widget.onChanged!(item.value);
                },
          child: DefaultTextStyle(
            style: appInputTextStyle,
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: item.alignment,
                    child: item.child,
                  ),
                ),
                if (isSelected)
                  Icon(
                    Icons.check,
                    color: colorScheme.primary,
                    size: 20,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _createItem(String name) async {
    final createItem = widget.onCreateItem;
    if (createItem == null || _creatingItem) return;
    setState(() => _creatingItem = true);
    try {
      final value = await createItem(name.trim());
      if (!mounted || value == null) return;
      setState(() {
        _selectedValue = value;
        _filterQuery = '';
        _setSearchText(name.trim());
      });
      _closeMenuAndUnfocus();
      widget.onChanged?.call(value);
    } finally {
      if (mounted) setState(() => _creatingItem = false);
    }
  }
}
