// Written by child_state_test.dart from test/api/public_api.txt; rewrite with
// UPDATE_CHILD_STATE=1.
part of 'child_state_test.dart';

final Map<String, Map<String, _Change>> _written = {
  'GlassActivityIndicator, label': {
    'animating': ({required on}) => GlassActivityIndicator(
      animating: on,
      label: _child,
    ),
    'size': ({required on}) => GlassActivityIndicator(
      size: on
          ? GlassActivityIndicatorSize.values.last
          : GlassActivityIndicatorSize.values.first,
      label: _child,
    ),
    'hidesWhenStopped': ({required on}) => GlassActivityIndicator(
      hidesWhenStopped: on,
      label: _child,
    ),
    'style': ({required on}) => GlassActivityIndicator(
      style: on ? const GlassActivityIndicatorStyle() : null,
      label: _child,
    ),
    'semanticLabel': ({required on}) => GlassActivityIndicator(
      semanticLabel: on ? 'other' : null,
      label: _child,
    ),
    'currentValueLabel': ({required on}) => GlassActivityIndicator(
      label: _child,
      currentValueLabel: on ? heldOther : null,
    ),
  },
  'GlassActivityIndicator, currentValueLabel': {
    'animating': ({required on}) => GlassActivityIndicator(
      animating: on,
      currentValueLabel: _child,
    ),
    'size': ({required on}) => GlassActivityIndicator(
      size: on
          ? GlassActivityIndicatorSize.values.last
          : GlassActivityIndicatorSize.values.first,
      currentValueLabel: _child,
    ),
    'hidesWhenStopped': ({required on}) => GlassActivityIndicator(
      hidesWhenStopped: on,
      currentValueLabel: _child,
    ),
    'style': ({required on}) => GlassActivityIndicator(
      style: on ? const GlassActivityIndicatorStyle() : null,
      currentValueLabel: _child,
    ),
    'semanticLabel': ({required on}) => GlassActivityIndicator(
      semanticLabel: on ? 'other' : null,
      currentValueLabel: _child,
    ),
    'label': ({required on}) => GlassActivityIndicator(
      label: on ? heldOther : null,
      currentValueLabel: _child,
    ),
  },
  'GlassAlert, title': {
    'message': ({required on}) => GlassAlert(
      actions: const [GlassAlertCancel(child: heldOther)],
      onChosen: (_) {},
      title: _child,
      message: on ? heldOther : null,
    ),
    'textFields': ({required on}) => on
        ? GlassAlert(
            actions: const [GlassAlertCancel(child: heldOther)],
            onChosen: (_) {},
            title: _child,
            textFields: const [GlassAlertTextField()],
          )
        : GlassAlert(
            actions: const [GlassAlertCancel(child: heldOther)],
            onChosen: (_) {},
            title: _child,
          ),
    'style': ({required on}) => GlassAlert(
      actions: const [GlassAlertCancel(child: heldOther)],
      onChosen: (_) {},
      title: _child,
      style: on ? const GlassAlertStyle() : null,
    ),
    'opacity': ({required on}) => GlassAlert(
      actions: const [GlassAlertCancel(child: heldOther)],
      onChosen: (_) {},
      title: _child,
      opacity: on ? MotionSelection(() => 0.5) : null,
    ),
  },
  'GlassAlert, message': {
    'title': ({required on}) => GlassAlert(
      actions: const [GlassAlertCancel(child: heldOther)],
      onChosen: (_) {},
      title: on ? heldOther : null,
      message: _child,
    ),
    'textFields': ({required on}) => on
        ? GlassAlert(
            actions: const [GlassAlertCancel(child: heldOther)],
            onChosen: (_) {},
            message: _child,
            textFields: const [GlassAlertTextField()],
          )
        : GlassAlert(
            actions: const [GlassAlertCancel(child: heldOther)],
            onChosen: (_) {},
            message: _child,
          ),
    'style': ({required on}) => GlassAlert(
      actions: const [GlassAlertCancel(child: heldOther)],
      onChosen: (_) {},
      message: _child,
      style: on ? const GlassAlertStyle() : null,
    ),
    'opacity': ({required on}) => GlassAlert(
      actions: const [GlassAlertCancel(child: heldOther)],
      onChosen: (_) {},
      message: _child,
      opacity: on ? MotionSelection(() => 0.5) : null,
    ),
  },
  'GlassArrangement, primary': {
    'layout': ({required on}) => on
        ? GlassArrangement(
            primary: _child,
            secondary: heldOther,
            layout: const GlassArrangementLayout.overlay(),
          )
        : GlassArrangement(
            primary: _child,
            secondary: heldOther,
          ),
  },
  'GlassArrangement, secondary': {
    'layout': ({required on}) => on
        ? GlassArrangement(
            primary: heldOther,
            secondary: _child,
            layout: const GlassArrangementLayout.overlay(),
          )
        : GlassArrangement(
            primary: heldOther,
            secondary: _child,
          ),
  },
  'GlassButton.clear, child': {
    'style': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: _child,
      style: on ? const GlassButtonStyle() : null,
    ),
    'statesController': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: _child,
      statesController: on ? heldStates : null,
    ),
    'isSelected': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: _child,
      isSelected: on ? true : null,
    ),
    'focusNode': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: _child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: _child,
      autofocus: on,
    ),
    'semanticLabel': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: _child,
      semanticLabel: on ? 'other' : null,
    ),
    'loading': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: _child,
      loading: on,
    ),
    'autorepeat': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: _child,
      autorepeat: on,
    ),
    'subtitle': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: _child,
      subtitle: on ? heldOther : null,
    ),
    'role': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: _child,
      role: on ? GlassButtonRole.values.last : GlassButtonRole.values.first,
    ),
  },
  'GlassButton.clear, subtitle': {
    'style': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: heldOther,
      style: on ? const GlassButtonStyle() : null,
      subtitle: _child,
    ),
    'statesController': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: heldOther,
      statesController: on ? heldStates : null,
      subtitle: _child,
    ),
    'isSelected': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: heldOther,
      isSelected: on ? true : null,
      subtitle: _child,
    ),
    'focusNode': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: heldOther,
      focusNode: on ? heldFocus : null,
      subtitle: _child,
    ),
    'autofocus': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: heldOther,
      autofocus: on,
      subtitle: _child,
    ),
    'semanticLabel': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: heldOther,
      semanticLabel: on ? 'other' : null,
      subtitle: _child,
    ),
    'loading': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: heldOther,
      loading: on,
      subtitle: _child,
    ),
    'autorepeat': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: heldOther,
      autorepeat: on,
      subtitle: _child,
    ),
    'role': ({required on}) => GlassButton.clear(
      onPressed: () {},
      child: heldOther,
      subtitle: _child,
      role: on ? GlassButtonRole.values.last : GlassButtonRole.values.first,
    ),
  },
  'GlassButtonFill, child': {
    'opacity': ({required on}) => on
        ? GlassButtonFill(
            color: heldColor,
            opacity: 1,
            child: _child,
          )
        : GlassButtonFill(
            color: heldColor,
            child: _child,
          ),
    'shape': ({required on}) => GlassButtonFill(
      color: heldColor,
      shape: on ? const LiquidOval() : null,
      child: _child,
    ),
    'controlSize': ({required on}) => GlassButtonFill(
      color: heldColor,
      controlSize: on
          ? GlassControlSize.values.last
          : GlassControlSize.values.first,
      child: _child,
    ),
  },
  'GlassButtonLabel, child': {
    'iconColor': ({required on}) => GlassButtonLabel(
      foregroundColor: heldColor,
      child: _child,
      iconColor: on ? heldColor : null,
    ),
    'textStyle': ({required on}) => GlassButtonLabel(
      foregroundColor: heldColor,
      child: _child,
      textStyle: on ? const TextStyle(fontSize: 15) : null,
    ),
    'controlSize': ({required on}) => GlassButtonLabel(
      foregroundColor: heldColor,
      child: _child,
      controlSize: on
          ? GlassControlSize.values.last
          : GlassControlSize.values.first,
    ),
    'iconSize': ({required on}) => on
        ? GlassButtonLabel(
            foregroundColor: heldColor,
            child: _child,
            iconSize: 1,
          )
        : GlassButtonLabel(
            foregroundColor: heldColor,
            child: _child,
          ),
    'padding': ({required on}) => GlassButtonLabel(
      foregroundColor: heldColor,
      child: _child,
      padding: on ? const EdgeInsets.all(3) : null,
    ),
    'minimumSize': ({required on}) => on
        ? GlassButtonLabel(
            foregroundColor: heldColor,
            child: _child,
            minimumSize: const Size(80, 60),
          )
        : GlassButtonLabel(
            foregroundColor: heldColor,
            child: _child,
          ),
    'loading': ({required on}) => GlassButtonLabel(
      foregroundColor: heldColor,
      child: _child,
      loading: on,
    ),
  },
  'GlassContainer, child': {
    'spacing': ({required on}) => GlassContainer(
      child: _child,
      spacing: on ? 1 : null,
    ),
    'variant': ({required on}) => on
        ? GlassContainer(
            child: _child,
            variant: GlassContainerVariant.toolbar,
          )
        : GlassContainer(
            child: _child,
          ),
    'controller': ({required on}) => GlassContainer(
      child: _child,
      controller: on ? heldContainer : null,
    ),
  },
  'GlassContentScroll, child': {
    'edgeEffects': ({required on}) => on
        ? GlassContentScroll(
            child: _child,
            edgeEffects: heldEdges,
          )
        : GlassContentScroll(
            child: _child,
          ),
    'notificationPredicate': ({required on}) => on
        ? GlassContentScroll(
            child: _child,
            notificationPredicate: (_) => true,
          )
        : GlassContentScroll(
            child: _child,
          ),
    'onScrollToTop': ({required on}) => GlassContentScroll(
      child: _child,
      onScrollToTop: on ? () {} : null,
    ),
    'keyboardDismissBehavior': ({required on}) => GlassContentScroll(
      child: _child,
      keyboardDismissBehavior: on
          ? GlassKeyboardDismissBehavior.values.last
          : GlassKeyboardDismissBehavior.values.first,
    ),
    'showsIndicators': ({required on}) => GlassContentScroll(
      child: _child,
      showsIndicators: on,
    ),
    'indicatorsFlashTrigger': ({required on}) => GlassContentScroll(
      child: _child,
      indicatorsFlashTrigger: on ? 'other' : null,
    ),
  },
  'GlassContextMenu, child': {
    'borderRadius': ({required on}) => on
        ? GlassContextMenu(
            menuChildren: heldEntries,
            child: _child,
            borderRadius: const BorderRadius.all(Radius.circular(8)),
          )
        : GlassContextMenu(
            menuChildren: heldEntries,
            child: _child,
          ),
    'controller': ({required on}) => GlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      controller: on ? heldMenu : null,
    ),
    'onOpen': ({required on}) => GlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      onOpen: on ? () {} : null,
    ),
    'onClose': ({required on}) => GlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      onClose: on ? () {} : null,
    ),
    'enabled': ({required on}) => GlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      enabled: on,
    ),
    'semanticLabel': ({required on}) => GlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      semanticLabel: on ? 'other' : null,
    ),
    'menuOrder': ({required on}) => GlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      menuOrder: on ? GlassMenuOrder.values.last : GlassMenuOrder.values.first,
    ),
    'style': ({required on}) => GlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      style: on ? const GlassMenuStyle() : null,
    ),
    'onPreviewPressed': ({required on}) => GlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      onPreviewPressed: on ? (_) {} : null,
    ),
    'statesController': ({required on}) => GlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => GlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      focusNode: on ? heldFocus : null,
    ),
  },
  'GlassDefaultTextStyle, child': {
    'style': ({required on}) => GlassDefaultTextStyle(
      role: GlassTextRole.values.last,
      child: _child,
      style: on ? const TextStyle(fontSize: 15) : null,
    ),
    'maxTextScale': ({required on}) => GlassDefaultTextStyle(
      role: GlassTextRole.values.last,
      child: _child,
      maxTextScale: on ? 1 : null,
    ),
    'textAlign': ({required on}) => GlassDefaultTextStyle(
      role: GlassTextRole.values.last,
      child: _child,
      textAlign: on ? TextAlign.values.last : null,
    ),
    'maxLines': ({required on}) => GlassDefaultTextStyle(
      role: GlassTextRole.values.last,
      child: _child,
      maxLines: on ? 1 : null,
    ),
    'overflow': ({required on}) => GlassDefaultTextStyle(
      role: GlassTextRole.values.last,
      child: _child,
      overflow: on ? TextOverflow.values.last : null,
    ),
  },
  'GlassEnvironmentOverride, child': {
    'formFactor': ({required on}) => GlassEnvironmentOverride(
      child: _child,
      formFactor: on ? GlassFormFactor.values.last : null,
    ),
    'horizontalSizeClass': ({required on}) => GlassEnvironmentOverride(
      child: _child,
      horizontalSizeClass: on ? GlassSizeClass.values.last : null,
    ),
    'verticalSizeClass': ({required on}) => GlassEnvironmentOverride(
      child: _child,
      verticalSizeClass: on ? GlassSizeClass.values.last : null,
    ),
    'windowControls': ({required on}) => GlassEnvironmentOverride(
      child: _child,
      windowControls: on ? const GlassWindowControls(left: 60) : null,
    ),
    'barColumn': ({required on}) => GlassEnvironmentOverride(
      child: _child,
      barColumn: on ? GlassBarColumn.none : null,
    ),
    'occlusions': ({required on}) => GlassEnvironmentOverride(
      child: _child,
      occlusions: on ? const [Rect.fromLTWH(0, 0, 10, 10)] : null,
    ),
    'windowCornerRadius': ({required on}) => GlassEnvironmentOverride(
      child: _child,
      windowCornerRadius: on ? 1 : null,
    ),
  },
  'GlassFloatingTabBar.custom, bar': {
    'metrics': ({required on}) => GlassFloatingTabBar.custom(
      bar: _child,
      height: 1,
      child: heldOther,
      metrics: on ? GlassTabBarMetrics.compact : null,
    ),
    'backgroundColor': ({required on}) => GlassFloatingTabBar.custom(
      bar: _child,
      height: 1,
      child: heldOther,
      backgroundColor: on ? heldColor : null,
    ),
  },
  'GlassFloatingTabBar.custom, child': {
    'metrics': ({required on}) => GlassFloatingTabBar.custom(
      bar: heldOther,
      height: 1,
      child: _child,
      metrics: on ? GlassTabBarMetrics.compact : null,
    ),
    'backgroundColor': ({required on}) => GlassFloatingTabBar.custom(
      bar: heldOther,
      height: 1,
      child: _child,
      backgroundColor: on ? heldColor : null,
    ),
  },
  'GlassFloatingTabBar, child': {
    'backgroundColor': ({required on}) => GlassFloatingTabBar(
      tabBar: const GlassTabBar(
        destinations: heldDestinations,
        selectedIndex: 0,
        onDestinationSelected: null,
      ),
      child: _child,
      backgroundColor: on ? heldColor : null,
    ),
  },
  'GlassGroup, child': {
    'spacing': ({required on}) => GlassGroup(
      child: _child,
      spacing: on ? 1 : null,
    ),
  },
  'GlassHighlightPaint.held, child': {
    'focusColor': ({required on}) => GlassHighlightPaint.held(
      heldStates: const {WidgetState.pressed},
      focusColor: on ? heldColor : null,
      child: _child,
    ),
    'hoverColor': ({required on}) => GlassHighlightPaint.held(
      heldStates: const {WidgetState.pressed},
      hoverColor: on ? heldColor : null,
      child: _child,
    ),
    'tint': ({required on}) => GlassHighlightPaint.held(
      heldStates: const {WidgetState.pressed},
      tint: on ? heldColor : null,
      child: _child,
    ),
    'shape': ({required on}) => on
        ? GlassHighlightPaint.held(
            heldStates: const {WidgetState.pressed},
            shape: const LiquidOval(),
            child: _child,
          )
        : GlassHighlightPaint.held(
            heldStates: const {WidgetState.pressed},
            child: _child,
          ),
    'inside': ({required on}) => GlassHighlightPaint.held(
      heldStates: const {WidgetState.pressed},
      inside: on,
      child: _child,
    ),
    'wash': ({required on}) => GlassHighlightPaint.held(
      heldStates: const {WidgetState.pressed},
      wash: on,
      child: _child,
    ),
    'pressColor': ({required on}) => GlassHighlightPaint.held(
      heldStates: const {WidgetState.pressed},
      pressColor: on ? heldColor : null,
      child: _child,
    ),
    'pressed': ({required on}) => GlassHighlightPaint.held(
      heldStates: const {WidgetState.pressed},
      pressed: on ? heldHalf : null,
      child: _child,
    ),
    'focusFillColor': ({required on}) => GlassHighlightPaint.held(
      heldStates: const {WidgetState.pressed},
      focusFillColor: on ? heldColor : null,
      child: _child,
    ),
  },
  'GlassHighlightPaint, child': {
    'focusColor': ({required on}) => GlassHighlightPaint(
      statesListenable: heldStates,
      focusColor: on ? heldColor : null,
      child: _child,
    ),
    'hoverColor': ({required on}) => GlassHighlightPaint(
      statesListenable: heldStates,
      hoverColor: on ? heldColor : null,
      child: _child,
    ),
    'tint': ({required on}) => GlassHighlightPaint(
      statesListenable: heldStates,
      tint: on ? heldColor : null,
      child: _child,
    ),
    'shape': ({required on}) => on
        ? GlassHighlightPaint(
            statesListenable: heldStates,
            shape: const LiquidOval(),
            child: _child,
          )
        : GlassHighlightPaint(
            statesListenable: heldStates,
            child: _child,
          ),
    'inside': ({required on}) => GlassHighlightPaint(
      statesListenable: heldStates,
      inside: on,
      child: _child,
    ),
    'wash': ({required on}) => GlassHighlightPaint(
      statesListenable: heldStates,
      wash: on,
      child: _child,
    ),
    'pressColor': ({required on}) => GlassHighlightPaint(
      statesListenable: heldStates,
      pressColor: on ? heldColor : null,
      child: _child,
    ),
    'pressed': ({required on}) => GlassHighlightPaint(
      statesListenable: heldStates,
      pressed: on ? heldHalf : null,
      child: _child,
    ),
    'focusFillColor': ({required on}) => GlassHighlightPaint(
      statesListenable: heldStates,
      focusFillColor: on ? heldColor : null,
      child: _child,
    ),
  },
  'GlassIsland.live, child': {
    'id': ({required on}) => GlassContainer(
      child: GlassIsland.live(
        frame: MotionSelection(() => const GlassFrame()),
        child: _child,
        id: on ? 'other' : null,
      ),
    ),
    'namespace': ({required on}) => GlassContainer(
      child: GlassIsland.live(
        frame: MotionSelection(() => const GlassFrame()),
        child: _child,
        namespace: on ? heldNamespace : null,
      ),
    ),
    'role': ({required on}) => GlassContainer(
      child: GlassIsland.live(
        frame: MotionSelection(() => const GlassFrame()),
        child: _child,
        role: on ? GlassRole.values.last : GlassRole.values.first,
      ),
    ),
    'glass': ({required on}) => on
        ? GlassContainer(
            child: GlassIsland.live(
              frame: MotionSelection(() => const GlassFrame()),
              child: _child,
              glass: const Glass.clear(),
            ),
          )
        : GlassContainer(
            child: GlassIsland.live(
              frame: MotionSelection(() => const GlassFrame()),
              child: _child,
            ),
          ),
    'statesListenable': ({required on}) => GlassContainer(
      child: GlassIsland.live(
        frame: MotionSelection(() => const GlassFrame()),
        child: _child,
        statesListenable: on ? heldStates : null,
      ),
    ),
    'carriesChild': ({required on}) => GlassContainer(
      child: GlassIsland.live(
        frame: MotionSelection(() => const GlassFrame()),
        child: _child,
        carriesChild: on,
      ),
    ),
    'controller': ({required on}) => GlassContainer(
      child: GlassIsland.live(
        frame: MotionSelection(() => const GlassFrame()),
        child: _child,
        controller: on ? heldIsland : null,
      ),
    ),
    'transition': ({required on}) => GlassContainer(
      child: GlassIsland.live(
        frame: MotionSelection(() => const GlassFrame()),
        child: _child,
        transition: on
            ? GlassIslandTransition.values.last
            : GlassIslandTransition.values.first,
      ),
    ),
  },
  'GlassIsland, child': {
    'id': ({required on}) => GlassContainer(
      child: GlassIsland(
        child: _child,
        id: on ? 'other' : null,
      ),
    ),
    'namespace': ({required on}) => GlassContainer(
      child: GlassIsland(
        child: _child,
        namespace: on ? heldNamespace : null,
      ),
    ),
    'union': ({required on}) => GlassContainer(
      child: GlassIsland(
        child: _child,
        union: on ? 'other' : null,
      ),
    ),
    'shape': ({required on}) => on
        ? GlassContainer(
            child: GlassIsland(
              child: _child,
              shape: const LiquidOval(),
            ),
          )
        : GlassContainer(
            child: GlassIsland(
              child: _child,
            ),
          ),
    'glass': ({required on}) => on
        ? GlassContainer(
            child: GlassIsland(
              child: _child,
              glass: const Glass.clear(),
            ),
          )
        : GlassContainer(
            child: GlassIsland(
              child: _child,
            ),
          ),
    'transition': ({required on}) => GlassContainer(
      child: GlassIsland(
        child: _child,
        transition: on
            ? GlassIslandTransition.values.last
            : GlassIslandTransition.values.first,
      ),
    ),
    'interactive': ({required on}) => GlassContainer(
      child: GlassIsland(
        child: _child,
        interactive: on,
      ),
    ),
    'carriesChild': ({required on}) => GlassContainer(
      child: GlassIsland(
        child: _child,
        carriesChild: on,
      ),
    ),
    'controller': ({required on}) => GlassContainer(
      child: GlassIsland(
        child: _child,
        controller: on ? heldIsland : null,
      ),
    ),
  },
  'GlassKeyboardBar, bar': {
    'gap': ({required on}) => on
        ? GlassKeyboardBar(
            bar: _child,
            child: heldOther,
            gap: 1,
          )
        : GlassKeyboardBar(
            bar: _child,
            child: heldOther,
          ),
    'panel': ({required on}) => GlassKeyboardBar(
      bar: _child,
      child: heldOther,
      panel: on ? heldOther : null,
    ),
    'panelHeight': ({required on}) => GlassKeyboardBar(
      bar: _child,
      child: heldOther,
      panelHeight: on ? 1 : null,
    ),
    'onPanelDismissed': ({required on}) => GlassKeyboardBar(
      bar: _child,
      child: heldOther,
      onPanelDismissed: on ? () {} : null,
    ),
  },
  'GlassKeyboardBar, child': {
    'gap': ({required on}) => on
        ? GlassKeyboardBar(
            bar: heldOther,
            child: _child,
            gap: 1,
          )
        : GlassKeyboardBar(
            bar: heldOther,
            child: _child,
          ),
    'panel': ({required on}) => GlassKeyboardBar(
      bar: heldOther,
      child: _child,
      panel: on ? heldOther : null,
    ),
    'panelHeight': ({required on}) => GlassKeyboardBar(
      bar: heldOther,
      child: _child,
      panelHeight: on ? 1 : null,
    ),
    'onPanelDismissed': ({required on}) => GlassKeyboardBar(
      bar: heldOther,
      child: _child,
      onPanelDismissed: on ? () {} : null,
    ),
  },
  'GlassKeyboardBar, panel': {
    'gap': ({required on}) => on
        ? GlassKeyboardBar(
            bar: heldOther,
            child: heldOther,
            gap: 1,
            panel: _child,
          )
        : GlassKeyboardBar(
            bar: heldOther,
            child: heldOther,
            panel: _child,
          ),
    'panelHeight': ({required on}) => GlassKeyboardBar(
      bar: heldOther,
      child: heldOther,
      panel: _child,
      panelHeight: on ? 1 : null,
    ),
    'onPanelDismissed': ({required on}) => GlassKeyboardBar(
      bar: heldOther,
      child: heldOther,
      panel: _child,
      onPanelDismissed: on ? () {} : null,
    ),
  },
  'GlassKeyboardInsets, child': {
    'data': ({required on}) => GlassKeyboardInsets(
      height: 1,
      restHeight: 1,
      child: _child,
      data: on ? const MediaQueryData() : null,
    ),
  },
  'GlassLargeContentViewer, child': {
    'title': ({required on}) => GlassLargeContentViewer(
      child: _child,
      title: on ? 'other' : null,
      icon: heldOther,
    ),
    'enabled': ({required on}) => GlassLargeContentViewer(
      child: _child,
      icon: heldOther,
      enabled: on,
    ),
  },
  'GlassListBackground, child': {
    'color': ({required on}) => on
        ? GlassListBackground(
            color: heldColor,
            child: _child,
          )
        : GlassListBackground(
            child: _child,
          ),
  },
  'GlassListContextMenu, child': {
    'onPrimaryAction': ({required on}) => GlassListContextMenu(
      menuBuilder: (_, _) => heldEntries,
      child: _child,
      onPrimaryAction: on ? (_) {} : null,
    ),
    'style': ({required on}) => GlassListContextMenu(
      menuBuilder: (_, _) => heldEntries,
      child: _child,
      style: on ? const GlassMenuStyle() : null,
    ),
  },
  'GlassListEditing, child': {
    'selection': ({required on}) => GlassListEditing(
      editing: true,
      child: _child,
      selection: on ? heldSelection : null,
    ),
  },
  'GlassListRow, title': {
    'subtitle': ({required on}) => GlassListRow(
      title: _child,
      subtitle: on ? heldOther : null,
    ),
    'detail': ({required on}) => GlassListRow(
      title: _child,
      detail: on ? heldOther : null,
    ),
    'leading': ({required on}) => GlassListRow(
      title: _child,
      leading: on ? heldOther : null,
    ),
    'accessories': ({required on}) => on
        ? GlassListRow(
            title: _child,
            accessories: const [GlassListAccessory.disclosureIndicator()],
          )
        : GlassListRow(
            title: _child,
          ),
    'onPressed': ({required on}) => GlassListRow(
      title: _child,
      onPressed: on ? () {} : null,
    ),
    'onLongPress': ({required on}) => GlassListRow(
      title: _child,
      onLongPress: on ? () {} : null,
    ),
    'enabled': ({required on}) => GlassListRow(
      title: _child,
      enabled: on,
    ),
    'destructive': ({required on}) => GlassListRow(
      title: _child,
      destructive: on,
    ),
    'isSelected': ({required on}) => GlassListRow(
      title: _child,
      isSelected: on,
    ),
    'showsSeparator': ({required on}) => GlassListRow(
      title: _child,
      showsSeparator: on ? true : null,
    ),
    'style': ({required on}) => GlassListRow(
      title: _child,
      style: on ? const GlassListStyle() : null,
    ),
    'statesController': ({required on}) => GlassListRow(
      title: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => GlassListRow(
      title: _child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => GlassListRow(
      title: _child,
      autofocus: on,
    ),
    'id': ({required on}) => GlassListRow(
      title: _child,
      id: on ? 'other' : null,
    ),
    'expanded': ({required on}) => GlassListRow(
      title: _child,
      expanded: on,
    ),
    'indentationLevel': ({required on}) => GlassListRow(
      title: _child,
      indentationLevel: on ? 1 : null,
    ),
    'header': ({required on}) => GlassListRow(
      title: _child,
      header: on,
    ),
  },
  'GlassListRow, subtitle': {
    'detail': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      detail: on ? heldOther : null,
    ),
    'leading': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      leading: on ? heldOther : null,
    ),
    'accessories': ({required on}) => on
        ? GlassListRow(
            title: heldOther,
            subtitle: _child,
            accessories: const [GlassListAccessory.disclosureIndicator()],
          )
        : GlassListRow(
            title: heldOther,
            subtitle: _child,
          ),
    'onPressed': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      onPressed: on ? () {} : null,
    ),
    'onLongPress': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      onLongPress: on ? () {} : null,
    ),
    'enabled': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      enabled: on,
    ),
    'destructive': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      destructive: on,
    ),
    'isSelected': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      isSelected: on,
    ),
    'showsSeparator': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      showsSeparator: on ? true : null,
    ),
    'style': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      style: on ? const GlassListStyle() : null,
    ),
    'statesController': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      autofocus: on,
    ),
    'id': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      id: on ? 'other' : null,
    ),
    'expanded': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      expanded: on,
    ),
    'indentationLevel': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      indentationLevel: on ? 1 : null,
    ),
    'header': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: _child,
      header: on,
    ),
  },
  'GlassListRow, detail': {
    'subtitle': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: on ? heldOther : null,
      detail: _child,
    ),
    'leading': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      leading: on ? heldOther : null,
    ),
    'accessories': ({required on}) => on
        ? GlassListRow(
            title: heldOther,
            detail: _child,
            accessories: const [GlassListAccessory.disclosureIndicator()],
          )
        : GlassListRow(
            title: heldOther,
            detail: _child,
          ),
    'onPressed': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      onPressed: on ? () {} : null,
    ),
    'onLongPress': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      onLongPress: on ? () {} : null,
    ),
    'enabled': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      enabled: on,
    ),
    'destructive': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      destructive: on,
    ),
    'isSelected': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      isSelected: on,
    ),
    'showsSeparator': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      showsSeparator: on ? true : null,
    ),
    'style': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      style: on ? const GlassListStyle() : null,
    ),
    'statesController': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      autofocus: on,
    ),
    'id': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      id: on ? 'other' : null,
    ),
    'expanded': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      expanded: on,
    ),
    'indentationLevel': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      indentationLevel: on ? 1 : null,
    ),
    'header': ({required on}) => GlassListRow(
      title: heldOther,
      detail: _child,
      header: on,
    ),
  },
  'GlassListRow, leading': {
    'subtitle': ({required on}) => GlassListRow(
      title: heldOther,
      subtitle: on ? heldOther : null,
      leading: _child,
    ),
    'detail': ({required on}) => GlassListRow(
      title: heldOther,
      detail: on ? heldOther : null,
      leading: _child,
    ),
    'accessories': ({required on}) => on
        ? GlassListRow(
            title: heldOther,
            leading: _child,
            accessories: const [GlassListAccessory.disclosureIndicator()],
          )
        : GlassListRow(
            title: heldOther,
            leading: _child,
          ),
    'onPressed': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      onPressed: on ? () {} : null,
    ),
    'onLongPress': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      onLongPress: on ? () {} : null,
    ),
    'enabled': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      enabled: on,
    ),
    'destructive': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      destructive: on,
    ),
    'isSelected': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      isSelected: on,
    ),
    'showsSeparator': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      showsSeparator: on ? true : null,
    ),
    'style': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      style: on ? const GlassListStyle() : null,
    ),
    'statesController': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      autofocus: on,
    ),
    'id': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      id: on ? 'other' : null,
    ),
    'expanded': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      expanded: on,
    ),
    'indentationLevel': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      indentationLevel: on ? 1 : null,
    ),
    'header': ({required on}) => GlassListRow(
      title: heldOther,
      leading: _child,
      header: on,
    ),
  },
  'GlassListSection, children': {
    'rowAnimation': ({required on}) => on
        ? GlassListSection(
            children: const [_child],
            ids: const ['a'],
            rowAnimation: GlassListRowAnimation.fade,
          )
        : GlassListSection(
            children: const [_child],
            ids: const ['a'],
          ),
    'outlineLevelOf': ({required on}) => GlassListSection(
      children: const [_child],
      ids: const ['a'],
      outlineLevelOf: on ? (_) => 0 : null,
    ),
    'onReorderItem': ({required on}) => GlassListSection(
      children: const [_child],
      ids: const ['a'],
      onReorderItem: on ? (_, _) {} : null,
    ),
    'header': ({required on}) => GlassListSection(
      children: const [_child],
      ids: const ['a'],
      header: on ? heldOther : null,
    ),
    'footer': ({required on}) => GlassListSection(
      children: const [_child],
      ids: const ['a'],
      footer: on ? heldOther : null,
    ),
    'showsSeparators': ({required on}) => GlassListSection(
      children: const [_child],
      ids: const ['a'],
      showsSeparators: on ? true : null,
    ),
    'layout': ({required on}) => GlassListSection(
      children: const [_child],
      ids: const ['a'],
      layout: on ? GlassListLayout.values.last : GlassListLayout.values.first,
    ),
    'style': ({required on}) => GlassListSection(
      children: const [_child],
      ids: const ['a'],
      style: on ? const GlassListStyle() : null,
    ),
  },
  'GlassListSection, header': {
    'rowAnimation': ({required on}) => on
        ? GlassListSection(
            children: const [heldOther],
            ids: const ['a'],
            rowAnimation: GlassListRowAnimation.fade,
            header: _child,
          )
        : GlassListSection(
            children: const [heldOther],
            ids: const ['a'],
            header: _child,
          ),
    'outlineLevelOf': ({required on}) => GlassListSection(
      children: const [heldOther],
      ids: const ['a'],
      outlineLevelOf: on ? (_) => 0 : null,
      header: _child,
    ),
    'onReorderItem': ({required on}) => GlassListSection(
      children: const [heldOther],
      ids: const ['a'],
      onReorderItem: on ? (_, _) {} : null,
      header: _child,
    ),
    'footer': ({required on}) => GlassListSection(
      children: const [heldOther],
      ids: const ['a'],
      header: _child,
      footer: on ? heldOther : null,
    ),
    'showsSeparators': ({required on}) => GlassListSection(
      children: const [heldOther],
      ids: const ['a'],
      header: _child,
      showsSeparators: on ? true : null,
    ),
    'style': ({required on}) => GlassListSection(
      children: const [heldOther],
      ids: const ['a'],
      header: _child,
      style: on ? const GlassListStyle() : null,
    ),
  },
  'GlassListSection, footer': {
    'rowAnimation': ({required on}) => on
        ? GlassListSection(
            children: const [heldOther],
            ids: const ['a'],
            rowAnimation: GlassListRowAnimation.fade,
            footer: _child,
          )
        : GlassListSection(
            children: const [heldOther],
            ids: const ['a'],
            footer: _child,
          ),
    'outlineLevelOf': ({required on}) => GlassListSection(
      children: const [heldOther],
      ids: const ['a'],
      outlineLevelOf: on ? (_) => 0 : null,
      footer: _child,
    ),
    'onReorderItem': ({required on}) => GlassListSection(
      children: const [heldOther],
      ids: const ['a'],
      onReorderItem: on ? (_, _) {} : null,
      footer: _child,
    ),
    'header': ({required on}) => GlassListSection(
      children: const [heldOther],
      ids: const ['a'],
      header: on ? heldOther : null,
      footer: _child,
    ),
    'showsSeparators': ({required on}) => GlassListSection(
      children: const [heldOther],
      ids: const ['a'],
      footer: _child,
      showsSeparators: on ? true : null,
    ),
    'layout': ({required on}) => GlassListSection(
      children: const [heldOther],
      ids: const ['a'],
      footer: _child,
      layout: on ? GlassListLayout.values.last : GlassListLayout.values.first,
    ),
    'style': ({required on}) => GlassListSection(
      children: const [heldOther],
      ids: const ['a'],
      footer: _child,
      style: on ? const GlassListStyle() : null,
    ),
  },
  'GlassListSelection, child': {
    'labelOf': ({required on}) => GlassListSelection(
      controller: heldSelection,
      ids: const ['a'],
      child: _child,
      labelOf: on ? (id) => '$id' : null,
    ),
    'onPrimaryAction': ({required on}) => GlassListSelection(
      controller: heldSelection,
      ids: const ['a'],
      child: _child,
      onPrimaryAction: on ? (_) {} : null,
    ),
    'multiple': ({required on}) => GlassListSelection(
      controller: heldSelection,
      ids: const ['a'],
      child: _child,
      multiple: on,
    ),
    'focusNode': ({required on}) => GlassListSelection(
      controller: heldSelection,
      ids: const ['a'],
      child: _child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => GlassListSelection(
      controller: heldSelection,
      ids: const ['a'],
      child: _child,
      autofocus: on,
    ),
  },
  'GlassLoupe, child': {
    'zoom': ({required on}) => on
        ? GlassLoupe(
            at: heldOffset,
            open: heldHalf,
            child: _child,
            zoom: 1,
          )
        : GlassLoupe(
            at: heldOffset,
            open: heldHalf,
            child: _child,
          ),
    'size': ({required on}) => on
        ? GlassLoupe(
            at: heldOffset,
            open: heldHalf,
            child: _child,
            size: const Size(80, 60),
          )
        : GlassLoupe(
            at: heldOffset,
            open: heldHalf,
            child: _child,
          ),
    'lift': ({required on}) => on
        ? GlassLoupe(
            at: heldOffset,
            open: heldHalf,
            child: _child,
            lift: 1,
          )
        : GlassLoupe(
            at: heldOffset,
            open: heldHalf,
            child: _child,
          ),
    'shape': ({required on}) => GlassLoupe(
      at: heldOffset,
      open: heldHalf,
      child: _child,
      shape: on ? const LiquidOval() : null,
    ),
  },
  'GlassMaterialScope.opaque, child': {
    'color': ({required on}) => GlassMaterialScope.opaque(
      child: _child,
      color: on ? heldColor : null,
    ),
  },
  'GlassMenuAnchor, child': {
    'controller': ({required on}) => GlassMenuAnchor(
      menuChildren: heldEntries,
      child: _child,
      controller: on ? heldMenu : null,
    ),
    'onOpen': ({required on}) => GlassMenuAnchor(
      menuChildren: heldEntries,
      child: _child,
      onOpen: on ? () {} : null,
    ),
    'onClose': ({required on}) => GlassMenuAnchor(
      menuChildren: heldEntries,
      child: _child,
      onClose: on ? () {} : null,
    ),
    'enabled': ({required on}) => GlassMenuAnchor(
      menuChildren: heldEntries,
      child: _child,
      enabled: on,
    ),
    'semanticLabel': ({required on}) => GlassMenuAnchor(
      menuChildren: heldEntries,
      child: _child,
      semanticLabel: on ? 'other' : null,
    ),
    'menuOrder': ({required on}) => GlassMenuAnchor(
      menuChildren: heldEntries,
      child: _child,
      menuOrder: on ? GlassMenuOrder.values.last : GlassMenuOrder.values.first,
    ),
    'style': ({required on}) => GlassMenuAnchor(
      menuChildren: heldEntries,
      child: _child,
      style: on ? const GlassMenuStyle() : null,
    ),
    'sourceOf': ({required on}) => GlassMenuAnchor(
      menuChildren: heldEntries,
      child: _child,
      sourceOf: on ? (_) => null : null,
    ),
    'heldSource': ({required on}) => GlassMenuAnchor(
      menuChildren: heldEntries,
      child: _child,
      heldSource: on ? heldSource : null,
    ),
    'scalesOnTouch': ({required on}) => GlassMenuAnchor(
      menuChildren: heldEntries,
      child: _child,
      scalesOnTouch: on,
    ),
    'selection': ({required on}) => GlassMenuAnchor(
      menuChildren: heldEntries,
      child: _child,
      selection: on ? const GlassMenuSelection(value: 1) : null,
    ),
  },
  'GlassNavigationBar, title': {
    'leading': ({required on}) => on
        ? GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              leading: heldItems,
              title: _child,
              largeTitle: heldOther,
            ),
            child: heldOther,
          )
        : GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: _child,
              largeTitle: heldOther,
            ),
            child: heldOther,
          ),
    'subtitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: _child,
        subtitle: on ? heldOther : null,
        largeTitle: heldOther,
      ),
      child: heldOther,
    ),
    'titleMenu': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: _child,
        titleMenu: on ? heldEntries : null,
        largeTitle: heldOther,
      ),
      child: heldOther,
    ),
    'largeTitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: _child,
        largeTitle: on ? heldOther : null,
      ),
      child: heldOther,
    ),
    'largeSubtitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: _child,
        largeTitle: heldOther,
        largeSubtitle: on ? heldOther : null,
      ),
      child: heldOther,
    ),
    'trailing': ({required on}) => on
        ? GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: _child,
              largeTitle: heldOther,
              trailing: heldItems,
            ),
            child: heldOther,
          )
        : GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: _child,
              largeTitle: heldOther,
            ),
            child: heldOther,
          ),
    'automaticallyImplyLeading': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: _child,
        largeTitle: heldOther,
        automaticallyImplyLeading: on,
      ),
      child: heldOther,
    ),
    'leadingSupplementsBackButton': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: _child,
        largeTitle: heldOther,
        leadingSupplementsBackButton: on,
      ),
      child: heldOther,
    ),
    'previousPageTitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: _child,
        largeTitle: heldOther,
        previousPageTitle: on ? 'other' : null,
      ),
      child: heldOther,
    ),
    'backButtonDisplayMode': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: _child,
        largeTitle: heldOther,
        backButtonDisplayMode: on
            ? GlassBackButtonDisplayMode.values.last
            : GlassBackButtonDisplayMode.values.first,
      ),
      child: heldOther,
    ),
    'backButtonTooltip': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: _child,
        largeTitle: heldOther,
        backButtonTooltip: on ? 'other' : null,
      ),
      child: heldOther,
    ),
    'searchField': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: _child,
        largeTitle: heldOther,
        searchField: on ? heldOther : null,
      ),
      child: heldOther,
    ),
    'searchPlacement': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: _child,
        largeTitle: heldOther,
        searchPlacement: on
            ? GlassNavigationSearchPlacement.values.last
            : GlassNavigationSearchPlacement.values.first,
      ),
      child: heldOther,
    ),
    'style': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: _child,
        largeTitle: heldOther,
        style: on ? const GlassNavigationBarStyle() : null,
      ),
      child: heldOther,
    ),
  },
  'GlassNavigationBar, subtitle': {
    'leading': ({required on}) => on
        ? GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              leading: heldItems,
              title: heldOther,
              subtitle: _child,
              largeTitle: heldOther,
            ),
            child: heldOther,
          )
        : GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: heldOther,
              subtitle: _child,
              largeTitle: heldOther,
            ),
            child: heldOther,
          ),
    'title': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: on ? heldOther : null,
        subtitle: _child,
        largeTitle: heldOther,
      ),
      child: heldOther,
    ),
    'titleMenu': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: _child,
        titleMenu: on ? heldEntries : null,
        largeTitle: heldOther,
      ),
      child: heldOther,
    ),
    'largeTitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: _child,
        largeTitle: on ? heldOther : null,
      ),
      child: heldOther,
    ),
    'largeSubtitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: _child,
        largeTitle: heldOther,
        largeSubtitle: on ? heldOther : null,
      ),
      child: heldOther,
    ),
    'trailing': ({required on}) => on
        ? GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: heldOther,
              subtitle: _child,
              largeTitle: heldOther,
              trailing: heldItems,
            ),
            child: heldOther,
          )
        : GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: heldOther,
              subtitle: _child,
              largeTitle: heldOther,
            ),
            child: heldOther,
          ),
    'automaticallyImplyLeading': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: _child,
        largeTitle: heldOther,
        automaticallyImplyLeading: on,
      ),
      child: heldOther,
    ),
    'leadingSupplementsBackButton': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: _child,
        largeTitle: heldOther,
        leadingSupplementsBackButton: on,
      ),
      child: heldOther,
    ),
    'previousPageTitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: _child,
        largeTitle: heldOther,
        previousPageTitle: on ? 'other' : null,
      ),
      child: heldOther,
    ),
    'backButtonDisplayMode': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: _child,
        largeTitle: heldOther,
        backButtonDisplayMode: on
            ? GlassBackButtonDisplayMode.values.last
            : GlassBackButtonDisplayMode.values.first,
      ),
      child: heldOther,
    ),
    'backButtonTooltip': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: _child,
        largeTitle: heldOther,
        backButtonTooltip: on ? 'other' : null,
      ),
      child: heldOther,
    ),
    'searchField': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: _child,
        largeTitle: heldOther,
        searchField: on ? heldOther : null,
      ),
      child: heldOther,
    ),
    'searchPlacement': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: _child,
        largeTitle: heldOther,
        searchPlacement: on
            ? GlassNavigationSearchPlacement.values.last
            : GlassNavigationSearchPlacement.values.first,
      ),
      child: heldOther,
    ),
    'style': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: _child,
        largeTitle: heldOther,
        style: on ? const GlassNavigationBarStyle() : null,
      ),
      child: heldOther,
    ),
  },
  'GlassNavigationBar, largeTitle': {
    'leading': ({required on}) => on
        ? GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              leading: heldItems,
              title: heldOther,
              largeTitle: _child,
            ),
            child: heldOther,
          )
        : GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: heldOther,
              largeTitle: _child,
            ),
            child: heldOther,
          ),
    'subtitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: on ? heldOther : null,
        largeTitle: _child,
      ),
      child: heldOther,
    ),
    'titleMenu': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        titleMenu: on ? heldEntries : null,
        largeTitle: _child,
      ),
      child: heldOther,
    ),
    'largeSubtitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: _child,
        largeSubtitle: on ? heldOther : null,
      ),
      child: heldOther,
    ),
    'trailing': ({required on}) => on
        ? GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: heldOther,
              largeTitle: _child,
              trailing: heldItems,
            ),
            child: heldOther,
          )
        : GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: heldOther,
              largeTitle: _child,
            ),
            child: heldOther,
          ),
    'automaticallyImplyLeading': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: _child,
        automaticallyImplyLeading: on,
      ),
      child: heldOther,
    ),
    'leadingSupplementsBackButton': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: _child,
        leadingSupplementsBackButton: on,
      ),
      child: heldOther,
    ),
    'previousPageTitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: _child,
        previousPageTitle: on ? 'other' : null,
      ),
      child: heldOther,
    ),
    'backButtonDisplayMode': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: _child,
        backButtonDisplayMode: on
            ? GlassBackButtonDisplayMode.values.last
            : GlassBackButtonDisplayMode.values.first,
      ),
      child: heldOther,
    ),
    'backButtonTooltip': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: _child,
        backButtonTooltip: on ? 'other' : null,
      ),
      child: heldOther,
    ),
    'searchField': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: _child,
        searchField: on ? heldOther : null,
      ),
      child: heldOther,
    ),
    'searchPlacement': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: _child,
        searchPlacement: on
            ? GlassNavigationSearchPlacement.values.last
            : GlassNavigationSearchPlacement.values.first,
      ),
      child: heldOther,
    ),
    'style': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: _child,
        style: on ? const GlassNavigationBarStyle() : null,
      ),
      child: heldOther,
    ),
  },
  'GlassNavigationBar, largeSubtitle': {
    'leading': ({required on}) => on
        ? GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              leading: heldItems,
              title: heldOther,
              largeTitle: heldOther,
              largeSubtitle: _child,
            ),
            child: heldOther,
          )
        : GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: heldOther,
              largeTitle: heldOther,
              largeSubtitle: _child,
            ),
            child: heldOther,
          ),
    'title': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: on ? heldOther : null,
        largeTitle: heldOther,
        largeSubtitle: _child,
      ),
      child: heldOther,
    ),
    'subtitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: on ? heldOther : null,
        largeTitle: heldOther,
        largeSubtitle: _child,
      ),
      child: heldOther,
    ),
    'titleMenu': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        titleMenu: on ? heldEntries : null,
        largeTitle: heldOther,
        largeSubtitle: _child,
      ),
      child: heldOther,
    ),
    'trailing': ({required on}) => on
        ? GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: heldOther,
              largeTitle: heldOther,
              largeSubtitle: _child,
              trailing: heldItems,
            ),
            child: heldOther,
          )
        : GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: heldOther,
              largeTitle: heldOther,
              largeSubtitle: _child,
            ),
            child: heldOther,
          ),
    'automaticallyImplyLeading': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        largeSubtitle: _child,
        automaticallyImplyLeading: on,
      ),
      child: heldOther,
    ),
    'leadingSupplementsBackButton': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        largeSubtitle: _child,
        leadingSupplementsBackButton: on,
      ),
      child: heldOther,
    ),
    'previousPageTitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        largeSubtitle: _child,
        previousPageTitle: on ? 'other' : null,
      ),
      child: heldOther,
    ),
    'backButtonDisplayMode': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        largeSubtitle: _child,
        backButtonDisplayMode: on
            ? GlassBackButtonDisplayMode.values.last
            : GlassBackButtonDisplayMode.values.first,
      ),
      child: heldOther,
    ),
    'backButtonTooltip': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        largeSubtitle: _child,
        backButtonTooltip: on ? 'other' : null,
      ),
      child: heldOther,
    ),
    'searchField': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        largeSubtitle: _child,
        searchField: on ? heldOther : null,
      ),
      child: heldOther,
    ),
    'searchPlacement': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        largeSubtitle: _child,
        searchPlacement: on
            ? GlassNavigationSearchPlacement.values.last
            : GlassNavigationSearchPlacement.values.first,
      ),
      child: heldOther,
    ),
    'style': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        largeSubtitle: _child,
        style: on ? const GlassNavigationBarStyle() : null,
      ),
      child: heldOther,
    ),
  },
  'GlassNavigationBar, searchField': {
    'leading': ({required on}) => on
        ? GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              leading: heldItems,
              title: heldOther,
              largeTitle: heldOther,
              searchField: _child,
            ),
            child: heldOther,
          )
        : GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: heldOther,
              largeTitle: heldOther,
              searchField: _child,
            ),
            child: heldOther,
          ),
    'title': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: on ? heldOther : null,
        largeTitle: heldOther,
        searchField: _child,
      ),
      child: heldOther,
    ),
    'subtitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        subtitle: on ? heldOther : null,
        largeTitle: heldOther,
        searchField: _child,
      ),
      child: heldOther,
    ),
    'titleMenu': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        titleMenu: on ? heldEntries : null,
        largeTitle: heldOther,
        searchField: _child,
      ),
      child: heldOther,
    ),
    'largeTitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: on ? heldOther : null,
        searchField: _child,
      ),
      child: heldOther,
    ),
    'largeSubtitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        largeSubtitle: on ? heldOther : null,
        searchField: _child,
      ),
      child: heldOther,
    ),
    'trailing': ({required on}) => on
        ? GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: heldOther,
              largeTitle: heldOther,
              trailing: heldItems,
              searchField: _child,
            ),
            child: heldOther,
          )
        : GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: heldOther,
              largeTitle: heldOther,
              searchField: _child,
            ),
            child: heldOther,
          ),
    'automaticallyImplyLeading': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        automaticallyImplyLeading: on,
        searchField: _child,
      ),
      child: heldOther,
    ),
    'leadingSupplementsBackButton': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        leadingSupplementsBackButton: on,
        searchField: _child,
      ),
      child: heldOther,
    ),
    'previousPageTitle': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        previousPageTitle: on ? 'other' : null,
        searchField: _child,
      ),
      child: heldOther,
    ),
    'backButtonDisplayMode': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        backButtonDisplayMode: on
            ? GlassBackButtonDisplayMode.values.last
            : GlassBackButtonDisplayMode.values.first,
        searchField: _child,
      ),
      child: heldOther,
    ),
    'backButtonTooltip': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        backButtonTooltip: on ? 'other' : null,
        searchField: _child,
      ),
      child: heldOther,
    ),
    'searchPlacement': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        searchField: _child,
        searchPlacement: on
            ? GlassNavigationSearchPlacement.values.last
            : GlassNavigationSearchPlacement.values.first,
      ),
      child: heldOther,
    ),
    'style': ({required on}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: heldOther,
        largeTitle: heldOther,
        searchField: _child,
        style: on ? const GlassNavigationBarStyle() : null,
      ),
      child: heldOther,
    ),
  },
  'GlassPageScaffold, child': {
    'navigationBar': ({required on}) => GlassPageScaffold(
      child: _child,
      navigationBar: on ? const GlassNavigationBar(title: heldOther) : null,
    ),
    'toolbar': ({required on}) => GlassPageScaffold(
      child: _child,
      toolbar: on ? const GlassToolbar(items: heldItems) : null,
    ),
    'backgroundColor': ({required on}) => GlassPageScaffold(
      child: _child,
      backgroundColor: on ? heldColor : null,
    ),
    'resizeToAvoidBottomInset': ({required on}) => GlassPageScaffold(
      child: _child,
      resizeToAvoidBottomInset: on,
    ),
    'hidesTabBar': ({required on}) => GlassPageScaffold(
      child: _child,
      hidesTabBar: on,
    ),
  },
  'GlassPageView, children': {
    'controller': ({required on}) => GlassPageView(
      children: const [_child],
      controller: on ? heldPages : null,
    ),
    'onPageChanged': ({required on}) => GlassPageView(
      children: const [_child],
      onPageChanged: on ? (_) {} : null,
    ),
    'scrollDirection': ({required on}) => GlassPageView(
      children: const [_child],
      scrollDirection: on ? Axis.values.last : Axis.values.first,
    ),
    'pageSpacing': ({required on}) => on
        ? GlassPageView(
            children: const [_child],
            pageSpacing: 1,
          )
        : GlassPageView(
            children: const [_child],
          ),
    'indexDisplay': ({required on}) => GlassPageView(
      children: const [_child],
      indexDisplay: on
          ? GlassPageIndexDisplay.values.last
          : GlassPageIndexDisplay.values.first,
    ),
    'backgroundStyle': ({required on}) => GlassPageView(
      children: const [_child],
      backgroundStyle: on
          ? GlassPageControlBackground.values.last
          : GlassPageControlBackground.values.first,
    ),
    'semanticLabel': ({required on}) => GlassPageView(
      children: const [_child],
      semanticLabel: on ? 'other' : null,
    ),
  },
  'GlassPane.frame, child': {
    'covered': ({required on}) => on
        ? GlassPane.frame(
            const Rect.fromLTWH(0, 0, 10, 10),
            within: const Size(80, 60),
            child: _child,
            covered: const EdgeInsets.all(3),
          )
        : GlassPane.frame(
            const Rect.fromLTWH(0, 0, 10, 10),
            within: const Size(80, 60),
            child: _child,
          ),
  },
  'GlassPane, child': {
    'left': ({required on}) => GlassPane(
      child: _child,
      left: on,
    ),
    'top': ({required on}) => GlassPane(
      child: _child,
      top: on,
    ),
    'right': ({required on}) => GlassPane(
      child: _child,
      right: on,
    ),
    'bottom': ({required on}) => GlassPane(
      child: _child,
      bottom: on,
    ),
    'covered': ({required on}) => on
        ? GlassPane(
            child: _child,
            covered: const EdgeInsets.all(3),
          )
        : GlassPane(
            child: _child,
          ),
  },
  'GlassPresentationBoundary, child': {
    'stackHost': ({required on}) => GlassPresentationBoundary(
      level: GlassInterfaceLevel.values.last,
      child: _child,
      stackHost: on ? GlassSheetStackHost() : null,
    ),
  },
  'GlassProgressView, label': {
    'total': ({required on}) => on
        ? GlassProgressView(
            value: 1,
            total: 1,
            label: _child,
          )
        : GlassProgressView(
            value: 1,
            label: _child,
          ),
    'kind': ({required on}) => GlassProgressView(
      value: 1,
      kind: on
          ? GlassProgressViewKind.values.last
          : GlassProgressViewKind.values.first,
      label: _child,
    ),
    'animated': ({required on}) => GlassProgressView(
      value: 1,
      animated: on,
      label: _child,
    ),
    'style': ({required on}) => GlassProgressView(
      value: 1,
      style: on ? const GlassProgressViewStyle() : null,
      label: _child,
    ),
    'semanticLabel': ({required on}) => GlassProgressView(
      value: 1,
      semanticLabel: on ? 'other' : null,
      label: _child,
    ),
    'currentValueLabel': ({required on}) => GlassProgressView(
      value: 1,
      label: _child,
      currentValueLabel: on ? heldOther : null,
    ),
  },
  'GlassProgressView, currentValueLabel': {
    'total': ({required on}) => on
        ? GlassProgressView(
            value: 1,
            total: 1,
            currentValueLabel: _child,
          )
        : GlassProgressView(
            value: 1,
            currentValueLabel: _child,
          ),
    'kind': ({required on}) => GlassProgressView(
      value: 1,
      kind: on
          ? GlassProgressViewKind.values.last
          : GlassProgressViewKind.values.first,
      currentValueLabel: _child,
    ),
    'animated': ({required on}) => GlassProgressView(
      value: 1,
      animated: on,
      currentValueLabel: _child,
    ),
    'style': ({required on}) => GlassProgressView(
      value: 1,
      style: on ? const GlassProgressViewStyle() : null,
      currentValueLabel: _child,
    ),
    'semanticLabel': ({required on}) => GlassProgressView(
      value: 1,
      semanticLabel: on ? 'other' : null,
      currentValueLabel: _child,
    ),
    'label': ({required on}) => GlassProgressView(
      value: 1,
      label: on ? heldOther : null,
      currentValueLabel: _child,
    ),
  },
  'GlassProgressView.timer, label': {
    'countsDown': ({required on}) => GlassProgressView.timer(
      start: DateTime(2026),
      end: DateTime(2026),
      countsDown: on,
      label: _child,
    ),
    'kind': ({required on}) => GlassProgressView.timer(
      start: DateTime(2026),
      end: DateTime(2026),
      kind: on
          ? GlassProgressViewKind.values.last
          : GlassProgressViewKind.values.first,
      label: _child,
    ),
    'style': ({required on}) => GlassProgressView.timer(
      start: DateTime(2026),
      end: DateTime(2026),
      style: on ? const GlassProgressViewStyle() : null,
      label: _child,
    ),
    'semanticLabel': ({required on}) => GlassProgressView.timer(
      start: DateTime(2026),
      end: DateTime(2026),
      semanticLabel: on ? 'other' : null,
      label: _child,
    ),
    'currentValueLabel': ({required on}) => GlassProgressView.timer(
      start: DateTime(2026),
      end: DateTime(2026),
      label: _child,
      currentValueLabel: on ? heldOther : null,
    ),
  },
  'GlassProgressView.timer, currentValueLabel': {
    'countsDown': ({required on}) => GlassProgressView.timer(
      start: DateTime(2026),
      end: DateTime(2026),
      countsDown: on,
      currentValueLabel: _child,
    ),
    'kind': ({required on}) => GlassProgressView.timer(
      start: DateTime(2026),
      end: DateTime(2026),
      kind: on
          ? GlassProgressViewKind.values.last
          : GlassProgressViewKind.values.first,
      currentValueLabel: _child,
    ),
    'style': ({required on}) => GlassProgressView.timer(
      start: DateTime(2026),
      end: DateTime(2026),
      style: on ? const GlassProgressViewStyle() : null,
      currentValueLabel: _child,
    ),
    'semanticLabel': ({required on}) => GlassProgressView.timer(
      start: DateTime(2026),
      end: DateTime(2026),
      semanticLabel: on ? 'other' : null,
      currentValueLabel: _child,
    ),
    'label': ({required on}) => GlassProgressView.timer(
      start: DateTime(2026),
      end: DateTime(2026),
      label: on ? heldOther : null,
      currentValueLabel: _child,
    ),
  },
  'GlassScope, child': {
    'theme': ({required on}) => on
        ? GlassScope(
            child: _child,
            theme: const GlassThemeData(fontFamily: 'Ahem'),
          )
        : GlassScope(
            child: _child,
          ),
    'traits': ({required on}) => on
        ? GlassScope(
            child: _child,
            traits: const GlassTraitsOverrideData(highContrast: true),
          )
        : GlassScope(
            child: _child,
          ),
    'renderer': ({required on}) => on
        ? GlassScope(
            child: _child,
            renderer: const FlatGlassRenderer(),
          )
        : GlassScope(
            child: _child,
          ),
    'themeSpring': ({required on}) => on
        ? GlassScope(
            child: _child,
            themeSpring: Spring.smooth,
          )
        : GlassScope(
            child: _child,
          ),
    'barColumnBehavior': ({required on}) => GlassScope(
      child: _child,
      barColumnBehavior: on ? GlassBarColumnBehavior.values.last : null,
    ),
    'maxMotionFrameRate': ({required on}) => GlassScope(
      child: _child,
      maxMotionFrameRate: on ? 1 : null,
    ),
  },
  'GlassScrollIndicator, child': {
    'axis': ({required on}) => GlassScrollIndicator(
      controller: heldScroll,
      child: _child,
      axis: on ? Axis.values.last : Axis.values.first,
    ),
    'insets': ({required on}) => on
        ? GlassScrollIndicator(
            controller: heldScroll,
            child: _child,
            insets: const EdgeInsets.all(3),
          )
        : GlassScrollIndicator(
            controller: heldScroll,
            child: _child,
          ),
    'displayCorners': ({required on}) => on
        ? GlassScrollIndicator(
            controller: heldScroll,
            child: _child,
            displayCorners: BorderRadius.zero,
          )
        : GlassScrollIndicator(
            controller: heldScroll,
            child: _child,
          ),
    'shade': ({required on}) => GlassScrollIndicator(
      controller: heldScroll,
      child: _child,
      shade: on
          ? GlassScrollIndicatorShade.values.last
          : GlassScrollIndicatorShade.values.first,
    ),
    'luma': ({required on}) => GlassScrollIndicator(
      controller: heldScroll,
      child: _child,
      luma: on ? heldHalf : null,
    ),
    'flashTrigger': ({required on}) => GlassScrollIndicator(
      controller: heldScroll,
      child: _child,
      flashTrigger: on ? heldHalf : null,
    ),
    'style': ({required on}) => GlassScrollIndicator(
      controller: heldScroll,
      child: _child,
      style: on ? const GlassScrollIndicatorStyle() : null,
    ),
  },
  'GlassSectionIndex, child': {
    'onSelected': ({required on}) => GlassSectionIndex(
      titles: const ['A', 'B'],
      child: _child,
      onSelected: on ? (_) {} : null,
    ),
    'sectionForTitle': ({required on}) => GlassSectionIndex(
      titles: const ['A', 'B'],
      child: _child,
      sectionForTitle: on ? (index) => index : null,
    ),
    'layout': ({required on}) => GlassSectionIndex(
      titles: const ['A', 'B'],
      child: _child,
      layout: on ? GlassListLayout.values.last : null,
    ),
    'style': ({required on}) => GlassSectionIndex(
      titles: const ['A', 'B'],
      child: _child,
      style: on ? const GlassSectionIndexStyle() : null,
    ),
    'statesController': ({required on}) => GlassSectionIndex(
      titles: const ['A', 'B'],
      child: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => GlassSectionIndex(
      titles: const ['A', 'B'],
      child: _child,
      focusNode: on ? heldFocus : null,
    ),
    'semanticLabel': ({required on}) => GlassSectionIndex(
      titles: const ['A', 'B'],
      child: _child,
      semanticLabel: on ? 'other' : null,
    ),
  },
  'GlassSlider, minimumValueLabel': {
    'onChangeStart': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      onChangeStart: on ? (_) {} : null,
      minimumValueLabel: _child,
    ),
    'onChangeEnd': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      onChangeEnd: on ? (_) {} : null,
      minimumValueLabel: _child,
    ),
    'min': ({required on}) => on
        ? GlassSlider(
            value: 1,
            onChanged: (_) {},
            min: -1,
            minimumValueLabel: _child,
          )
        : GlassSlider(
            value: 1,
            onChanged: (_) {},
            minimumValueLabel: _child,
          ),
    'max': ({required on}) => on
        ? GlassSlider(
            value: 1,
            onChanged: (_) {},
            max: 1,
            minimumValueLabel: _child,
          )
        : GlassSlider(
            value: 1,
            onChanged: (_) {},
            minimumValueLabel: _child,
          ),
    'ticks': ({required on}) => on
        ? GlassSlider(
            value: 1,
            onChanged: (_) {},
            ticks: 1,
            minimumValueLabel: _child,
          )
        : GlassSlider(
            value: 1,
            onChanged: (_) {},
            minimumValueLabel: _child,
          ),
    'neutralValue': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      neutralValue: on ? 1 : null,
      minimumValueLabel: _child,
    ),
    'snapsToTicks': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      snapsToTicks: on,
      minimumValueLabel: _child,
    ),
    'enabledMin': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      enabledMin: on ? 1 : null,
      minimumValueLabel: _child,
    ),
    'enabledMax': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      enabledMax: on ? 1 : null,
      minimumValueLabel: _child,
    ),
    'adjustmentStep': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      adjustmentStep: on ? 1 : null,
      minimumValueLabel: _child,
    ),
    'animated': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      animated: on,
      minimumValueLabel: _child,
    ),
    'style': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      style: on ? const GlassSliderStyle() : null,
      minimumValueLabel: _child,
    ),
    'statesController': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      statesController: on ? heldStates : null,
      minimumValueLabel: _child,
    ),
    'focusNode': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      focusNode: on ? heldFocus : null,
      minimumValueLabel: _child,
    ),
    'autofocus': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      autofocus: on,
      minimumValueLabel: _child,
    ),
    'semanticLabel': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      semanticLabel: on ? 'other' : null,
      minimumValueLabel: _child,
    ),
    'semanticFormatterCallback': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      semanticFormatterCallback: on ? (value) => '$value' : null,
      minimumValueLabel: _child,
    ),
    'maximumValueLabel': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      minimumValueLabel: _child,
      maximumValueLabel: on ? heldOther : null,
    ),
    'showsThumb': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      minimumValueLabel: _child,
      showsThumb: on,
    ),
  },
  'GlassSlider, maximumValueLabel': {
    'onChangeStart': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      onChangeStart: on ? (_) {} : null,
      maximumValueLabel: _child,
    ),
    'onChangeEnd': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      onChangeEnd: on ? (_) {} : null,
      maximumValueLabel: _child,
    ),
    'min': ({required on}) => on
        ? GlassSlider(
            value: 1,
            onChanged: (_) {},
            min: -1,
            maximumValueLabel: _child,
          )
        : GlassSlider(
            value: 1,
            onChanged: (_) {},
            maximumValueLabel: _child,
          ),
    'max': ({required on}) => on
        ? GlassSlider(
            value: 1,
            onChanged: (_) {},
            max: 1,
            maximumValueLabel: _child,
          )
        : GlassSlider(
            value: 1,
            onChanged: (_) {},
            maximumValueLabel: _child,
          ),
    'ticks': ({required on}) => on
        ? GlassSlider(
            value: 1,
            onChanged: (_) {},
            ticks: 1,
            maximumValueLabel: _child,
          )
        : GlassSlider(
            value: 1,
            onChanged: (_) {},
            maximumValueLabel: _child,
          ),
    'neutralValue': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      neutralValue: on ? 1 : null,
      maximumValueLabel: _child,
    ),
    'snapsToTicks': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      snapsToTicks: on,
      maximumValueLabel: _child,
    ),
    'enabledMin': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      enabledMin: on ? 1 : null,
      maximumValueLabel: _child,
    ),
    'enabledMax': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      enabledMax: on ? 1 : null,
      maximumValueLabel: _child,
    ),
    'adjustmentStep': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      adjustmentStep: on ? 1 : null,
      maximumValueLabel: _child,
    ),
    'animated': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      animated: on,
      maximumValueLabel: _child,
    ),
    'style': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      style: on ? const GlassSliderStyle() : null,
      maximumValueLabel: _child,
    ),
    'statesController': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      statesController: on ? heldStates : null,
      maximumValueLabel: _child,
    ),
    'focusNode': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      focusNode: on ? heldFocus : null,
      maximumValueLabel: _child,
    ),
    'autofocus': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      autofocus: on,
      maximumValueLabel: _child,
    ),
    'semanticLabel': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      semanticLabel: on ? 'other' : null,
      maximumValueLabel: _child,
    ),
    'semanticFormatterCallback': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      semanticFormatterCallback: on ? (value) => '$value' : null,
      maximumValueLabel: _child,
    ),
    'minimumValueLabel': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      minimumValueLabel: on ? heldOther : null,
      maximumValueLabel: _child,
    ),
    'showsThumb': ({required on}) => GlassSlider(
      value: 1,
      onChanged: (_) {},
      maximumValueLabel: _child,
      showsThumb: on,
    ),
  },
  'GlassSliverListSection, header': {
    'rowAnimation': ({required on}) => on
        ? CustomScrollView(
            slivers: [
              GlassSliverListSection(
                itemBuilder: (_, _) => heldOther,
                itemCount: 1,
                ids: const ['a'],
                rowAnimation: GlassListRowAnimation.fade,
                header: _child,
              ),
            ],
          )
        : CustomScrollView(
            slivers: [
              GlassSliverListSection(
                itemBuilder: (_, _) => heldOther,
                itemCount: 1,
                ids: const ['a'],
                header: _child,
              ),
            ],
          ),
    'outlineLevelOf': ({required on}) => CustomScrollView(
      slivers: [
        GlassSliverListSection(
          itemBuilder: (_, _) => heldOther,
          itemCount: 1,
          ids: const ['a'],
          outlineLevelOf: on ? (_) => 0 : null,
          header: _child,
        ),
      ],
    ),
    'onReorderItem': ({required on}) => CustomScrollView(
      slivers: [
        GlassSliverListSection(
          itemBuilder: (_, _) => heldOther,
          itemCount: 1,
          ids: const ['a'],
          onReorderItem: on ? (_, _) {} : null,
          header: _child,
        ),
      ],
    ),
    'footer': ({required on}) => CustomScrollView(
      slivers: [
        GlassSliverListSection(
          itemBuilder: (_, _) => heldOther,
          itemCount: 1,
          ids: const ['a'],
          header: _child,
          footer: on ? heldOther : null,
        ),
      ],
    ),
    'showsSeparators': ({required on}) => CustomScrollView(
      slivers: [
        GlassSliverListSection(
          itemBuilder: (_, _) => heldOther,
          itemCount: 1,
          ids: const ['a'],
          header: _child,
          showsSeparators: on ? true : null,
        ),
      ],
    ),
    'style': ({required on}) => CustomScrollView(
      slivers: [
        GlassSliverListSection(
          itemBuilder: (_, _) => heldOther,
          itemCount: 1,
          ids: const ['a'],
          header: _child,
          style: on ? const GlassListStyle() : null,
        ),
      ],
    ),
  },
  'GlassSliverListSection, footer': {
    'rowAnimation': ({required on}) => on
        ? CustomScrollView(
            slivers: [
              GlassSliverListSection(
                itemBuilder: (_, _) => heldOther,
                itemCount: 1,
                ids: const ['a'],
                rowAnimation: GlassListRowAnimation.fade,
                footer: _child,
              ),
            ],
          )
        : CustomScrollView(
            slivers: [
              GlassSliverListSection(
                itemBuilder: (_, _) => heldOther,
                itemCount: 1,
                ids: const ['a'],
                footer: _child,
              ),
            ],
          ),
    'outlineLevelOf': ({required on}) => CustomScrollView(
      slivers: [
        GlassSliverListSection(
          itemBuilder: (_, _) => heldOther,
          itemCount: 1,
          ids: const ['a'],
          outlineLevelOf: on ? (_) => 0 : null,
          footer: _child,
        ),
      ],
    ),
    'onReorderItem': ({required on}) => CustomScrollView(
      slivers: [
        GlassSliverListSection(
          itemBuilder: (_, _) => heldOther,
          itemCount: 1,
          ids: const ['a'],
          onReorderItem: on ? (_, _) {} : null,
          footer: _child,
        ),
      ],
    ),
    'header': ({required on}) => CustomScrollView(
      slivers: [
        GlassSliverListSection(
          itemBuilder: (_, _) => heldOther,
          itemCount: 1,
          ids: const ['a'],
          header: on ? heldOther : null,
          footer: _child,
        ),
      ],
    ),
    'showsSeparators': ({required on}) => CustomScrollView(
      slivers: [
        GlassSliverListSection(
          itemBuilder: (_, _) => heldOther,
          itemCount: 1,
          ids: const ['a'],
          footer: _child,
          showsSeparators: on ? true : null,
        ),
      ],
    ),
    'layout': ({required on}) => CustomScrollView(
      slivers: [
        GlassSliverListSection(
          itemBuilder: (_, _) => heldOther,
          itemCount: 1,
          ids: const ['a'],
          footer: _child,
          layout: on
              ? GlassListLayout.values.last
              : GlassListLayout.values.first,
        ),
      ],
    ),
    'style': ({required on}) => CustomScrollView(
      slivers: [
        GlassSliverListSection(
          itemBuilder: (_, _) => heldOther,
          itemCount: 1,
          ids: const ['a'],
          footer: _child,
          style: on ? const GlassListStyle() : null,
        ),
      ],
    ),
  },
  'GlassSliverRefreshControl, title': {
    'controller': ({required on}) => CustomScrollView(
      slivers: [
        GlassSliverRefreshControl(
          onRefresh: () async {},
          controller: on ? heldRefresh : null,
          title: _child,
        ),
      ],
    ),
    'style': ({required on}) => CustomScrollView(
      slivers: [
        GlassSliverRefreshControl(
          onRefresh: () async {},
          style: on ? const GlassRefreshControlStyle() : null,
          title: _child,
        ),
      ],
    ),
  },
  'GlassSplitView, primary': {
    'restorationScopeId': ({required on}) => GlassSplitView(
      primary: _child,
      secondary: heldOther,
      restorationScopeId: on ? 'other' : null,
    ),
    'controller': ({required on}) => GlassSplitView(
      primary: _child,
      secondary: heldOther,
      controller: on ? heldSplit : null,
    ),
    'mode': ({required on}) => GlassSplitView(
      primary: _child,
      secondary: heldOther,
      mode: on ? GlassSplitViewMode.values.last : null,
    ),
    'primaryWidth': ({required on}) => on
        ? GlassSplitView(
            primary: _child,
            secondary: heldOther,
            primaryWidth: const GlassWidthRange(
              min: 200,
              preferred: 240,
              max: 300,
            ),
          )
        : GlassSplitView(
            primary: _child,
            secondary: heldOther,
          ),
    'minSecondaryWidth': ({required on}) => on
        ? GlassSplitView(
            primary: _child,
            secondary: heldOther,
            minSecondaryWidth: 1,
          )
        : GlassSplitView(
            primary: _child,
            secondary: heldOther,
          ),
    'resizable': ({required on}) => GlassSplitView(
      primary: _child,
      secondary: heldOther,
      resizable: on,
    ),
    'showsSidebarButton': ({required on}) => GlassSplitView(
      primary: _child,
      secondary: heldOther,
      showsSidebarButton: on,
    ),
    'style': ({required on}) => GlassSplitView(
      primary: _child,
      secondary: heldOther,
      style: on ? const GlassSplitViewStyle() : null,
    ),
    'semanticFormatterCallback': ({required on}) => GlassSplitView(
      primary: _child,
      secondary: heldOther,
      semanticFormatterCallback: on ? (value) => '$value' : null,
    ),
    'leadingInset': ({required on}) => on
        ? GlassSplitView(
            primary: _child,
            secondary: heldOther,
            leadingInset: 1,
          )
        : GlassSplitView(
            primary: _child,
            secondary: heldOther,
          ),
    'shortcuts': ({required on}) => GlassSplitView(
      primary: _child,
      secondary: heldOther,
      shortcuts: on ? const {} : null,
    ),
  },
  'GlassSplitView, secondary': {
    'restorationScopeId': ({required on}) => GlassSplitView(
      primary: heldOther,
      secondary: _child,
      restorationScopeId: on ? 'other' : null,
    ),
    'controller': ({required on}) => GlassSplitView(
      primary: heldOther,
      secondary: _child,
      controller: on ? heldSplit : null,
    ),
    'mode': ({required on}) => GlassSplitView(
      primary: heldOther,
      secondary: _child,
      mode: on ? GlassSplitViewMode.values.last : null,
    ),
    'primaryWidth': ({required on}) => on
        ? GlassSplitView(
            primary: heldOther,
            secondary: _child,
            primaryWidth: const GlassWidthRange(
              min: 200,
              preferred: 240,
              max: 300,
            ),
          )
        : GlassSplitView(
            primary: heldOther,
            secondary: _child,
          ),
    'minSecondaryWidth': ({required on}) => on
        ? GlassSplitView(
            primary: heldOther,
            secondary: _child,
            minSecondaryWidth: 1,
          )
        : GlassSplitView(
            primary: heldOther,
            secondary: _child,
          ),
    'resizable': ({required on}) => GlassSplitView(
      primary: heldOther,
      secondary: _child,
      resizable: on,
    ),
    'showsSidebarButton': ({required on}) => GlassSplitView(
      primary: heldOther,
      secondary: _child,
      showsSidebarButton: on,
    ),
    'style': ({required on}) => GlassSplitView(
      primary: heldOther,
      secondary: _child,
      style: on ? const GlassSplitViewStyle() : null,
    ),
    'semanticFormatterCallback': ({required on}) => GlassSplitView(
      primary: heldOther,
      secondary: _child,
      semanticFormatterCallback: on ? (value) => '$value' : null,
    ),
    'leadingInset': ({required on}) => on
        ? GlassSplitView(
            primary: heldOther,
            secondary: _child,
            leadingInset: 1,
          )
        : GlassSplitView(
            primary: heldOther,
            secondary: _child,
          ),
    'shortcuts': ({required on}) => GlassSplitView(
      primary: heldOther,
      secondary: _child,
      shortcuts: on ? const {} : null,
    ),
  },
  'GlassStepper.custom, decrementIcon': {
    'autorepeat': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      autorepeat: on,
      decrementIcon: _child,
    ),
    'style': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      style: on ? const GlassStepperStyle() : null,
      decrementIcon: _child,
    ),
    'incrementIcon': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      decrementIcon: _child,
      incrementIcon: on ? heldOther : null,
    ),
    'decrementSemanticLabel': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      decrementIcon: _child,
      decrementSemanticLabel: on ? 'other' : null,
    ),
    'incrementSemanticLabel': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      decrementIcon: _child,
      incrementSemanticLabel: on ? 'other' : null,
    ),
    'semanticLabel': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      decrementIcon: _child,
      semanticLabel: on ? 'other' : null,
    ),
    'statesController': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      decrementIcon: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      decrementIcon: _child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      decrementIcon: _child,
      autofocus: on,
    ),
  },
  'GlassStepper.custom, incrementIcon': {
    'autorepeat': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      autorepeat: on,
      incrementIcon: _child,
    ),
    'style': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      style: on ? const GlassStepperStyle() : null,
      incrementIcon: _child,
    ),
    'decrementIcon': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      decrementIcon: on ? heldOther : null,
      incrementIcon: _child,
    ),
    'decrementSemanticLabel': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      incrementIcon: _child,
      decrementSemanticLabel: on ? 'other' : null,
    ),
    'incrementSemanticLabel': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      incrementIcon: _child,
      incrementSemanticLabel: on ? 'other' : null,
    ),
    'semanticLabel': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      incrementIcon: _child,
      semanticLabel: on ? 'other' : null,
    ),
    'statesController': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      incrementIcon: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      incrementIcon: _child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => GlassStepper.custom(
      onIncrement: () {},
      onDecrement: () {},
      incrementIcon: _child,
      autofocus: on,
    ),
  },
  'GlassStepper, decrementIcon': {
    'onChangeStart': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      onChangeStart: on ? (_) {} : null,
      decrementIcon: _child,
    ),
    'onChangeEnd': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      onChangeEnd: on ? (_) {} : null,
      decrementIcon: _child,
    ),
    'min': ({required on}) => on
        ? GlassStepper(
            value: 1,
            onChanged: (_) {},
            min: 1,
            decrementIcon: _child,
          )
        : GlassStepper(
            value: 1,
            onChanged: (_) {},
            decrementIcon: _child,
          ),
    'max': ({required on}) => on
        ? GlassStepper(
            value: 1,
            onChanged: (_) {},
            max: 1,
            decrementIcon: _child,
          )
        : GlassStepper(
            value: 1,
            onChanged: (_) {},
            decrementIcon: _child,
          ),
    'step': ({required on}) => on
        ? GlassStepper(
            value: 1,
            onChanged: (_) {},
            step: 1,
            decrementIcon: _child,
          )
        : GlassStepper(
            value: 1,
            onChanged: (_) {},
            decrementIcon: _child,
          ),
    'wraps': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      wraps: on,
      decrementIcon: _child,
    ),
    'autorepeat': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      autorepeat: on,
      decrementIcon: _child,
    ),
    'style': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      style: on ? const GlassStepperStyle() : null,
      decrementIcon: _child,
    ),
    'incrementIcon': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      decrementIcon: _child,
      incrementIcon: on ? heldOther : null,
    ),
    'decrementSemanticLabel': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      decrementIcon: _child,
      decrementSemanticLabel: on ? 'other' : null,
    ),
    'incrementSemanticLabel': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      decrementIcon: _child,
      incrementSemanticLabel: on ? 'other' : null,
    ),
    'semanticFormatterCallback': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      decrementIcon: _child,
      semanticFormatterCallback: on ? (value) => '$value' : null,
    ),
    'semanticLabel': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      decrementIcon: _child,
      semanticLabel: on ? 'other' : null,
    ),
    'statesController': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      decrementIcon: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      decrementIcon: _child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      decrementIcon: _child,
      autofocus: on,
    ),
  },
  'GlassStepper, incrementIcon': {
    'onChangeStart': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      onChangeStart: on ? (_) {} : null,
      incrementIcon: _child,
    ),
    'onChangeEnd': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      onChangeEnd: on ? (_) {} : null,
      incrementIcon: _child,
    ),
    'min': ({required on}) => on
        ? GlassStepper(
            value: 1,
            onChanged: (_) {},
            min: 1,
            incrementIcon: _child,
          )
        : GlassStepper(
            value: 1,
            onChanged: (_) {},
            incrementIcon: _child,
          ),
    'max': ({required on}) => on
        ? GlassStepper(
            value: 1,
            onChanged: (_) {},
            max: 1,
            incrementIcon: _child,
          )
        : GlassStepper(
            value: 1,
            onChanged: (_) {},
            incrementIcon: _child,
          ),
    'step': ({required on}) => on
        ? GlassStepper(
            value: 1,
            onChanged: (_) {},
            step: 1,
            incrementIcon: _child,
          )
        : GlassStepper(
            value: 1,
            onChanged: (_) {},
            incrementIcon: _child,
          ),
    'wraps': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      wraps: on,
      incrementIcon: _child,
    ),
    'autorepeat': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      autorepeat: on,
      incrementIcon: _child,
    ),
    'style': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      style: on ? const GlassStepperStyle() : null,
      incrementIcon: _child,
    ),
    'decrementIcon': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      decrementIcon: on ? heldOther : null,
      incrementIcon: _child,
    ),
    'decrementSemanticLabel': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      incrementIcon: _child,
      decrementSemanticLabel: on ? 'other' : null,
    ),
    'incrementSemanticLabel': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      incrementIcon: _child,
      incrementSemanticLabel: on ? 'other' : null,
    ),
    'semanticFormatterCallback': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      incrementIcon: _child,
      semanticFormatterCallback: on ? (value) => '$value' : null,
    ),
    'semanticLabel': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      incrementIcon: _child,
      semanticLabel: on ? 'other' : null,
    ),
    'statesController': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      incrementIcon: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      incrementIcon: _child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => GlassStepper(
      value: 1,
      onChanged: (_) {},
      incrementIcon: _child,
      autofocus: on,
    ),
  },
  'GlassSurface.interactive, child': {
    'shape': ({required on}) => on
        ? GlassSurface.interactive(
            child: _child,
            shape: const LiquidOval(),
          )
        : GlassSurface.interactive(
            child: _child,
          ),
    'role': ({required on}) => GlassSurface.interactive(
      child: _child,
      role: on ? GlassRole.values.last : GlassRole.values.first,
    ),
    'glass': ({required on}) => on
        ? GlassSurface.interactive(
            child: _child,
            glass: const Glass.clear(),
          )
        : GlassSurface.interactive(
            child: _child,
          ),
    'lens': ({required on}) => on
        ? GlassSurface.interactive(
            child: _child,
            lens: const GlassLens.selection(),
          )
        : GlassSurface.interactive(
            child: _child,
          ),
    'statesListenable': ({required on}) => GlassSurface.interactive(
      child: _child,
      statesListenable: on ? heldStates : null,
    ),
    'focusColor': ({required on}) => GlassSurface.interactive(
      child: _child,
      focusColor: on ? heldColor : null,
    ),
    'hoverColor': ({required on}) => GlassSurface.interactive(
      child: _child,
      hoverColor: on ? heldColor : null,
    ),
  },
  'GlassSurface.live, child': {
    'role': ({required on}) => GlassSurface.live(
      frame: heldFrame,
      child: _child,
      role: on ? GlassRole.values.last : GlassRole.values.first,
    ),
    'glass': ({required on}) => on
        ? GlassSurface.live(
            frame: heldFrame,
            child: _child,
            glass: const Glass.clear(),
          )
        : GlassSurface.live(
            frame: heldFrame,
            child: _child,
          ),
    'lens': ({required on}) => on
        ? GlassSurface.live(
            frame: heldFrame,
            child: _child,
            lens: const GlassLens.selection(),
          )
        : GlassSurface.live(
            frame: heldFrame,
            child: _child,
          ),
    'statesListenable': ({required on}) => GlassSurface.live(
      frame: heldFrame,
      child: _child,
      statesListenable: on ? heldStates : null,
    ),
    'focusColor': ({required on}) => GlassSurface.live(
      frame: heldFrame,
      child: _child,
      focusColor: on ? heldColor : null,
    ),
    'hoverColor': ({required on}) => GlassSurface.live(
      frame: heldFrame,
      child: _child,
      hoverColor: on ? heldColor : null,
    ),
    'lensContent': ({required on}) => GlassSurface.live(
      frame: heldFrame,
      child: _child,
      lensContent: on ? ValueNotifier(null) : null,
    ),
  },
  'GlassSurface, child': {
    'shape': ({required on}) => on
        ? GlassSurface(
            child: _child,
            shape: const LiquidOval(),
          )
        : GlassSurface(
            child: _child,
          ),
    'outline': ({required on}) => GlassSurface(
      child: _child,
      outline: on ? const StadiumBorder() : null,
    ),
    'role': ({required on}) => GlassSurface(
      child: _child,
      role: on ? GlassRole.values.last : GlassRole.values.first,
    ),
    'glass': ({required on}) => on
        ? GlassSurface(
            child: _child,
            glass: const Glass.clear(),
          )
        : GlassSurface(
            child: _child,
          ),
    'lens': ({required on}) => on
        ? GlassSurface(
            child: _child,
            lens: const GlassLens.selection(),
          )
        : GlassSurface(
            child: _child,
          ),
    'statesListenable': ({required on}) => GlassSurface(
      child: _child,
      statesListenable: on ? heldStates : null,
    ),
    'focusColor': ({required on}) => GlassSurface(
      child: _child,
      focusColor: on ? heldColor : null,
    ),
    'hoverColor': ({required on}) => GlassSurface(
      child: _child,
      hoverColor: on ? heldColor : null,
    ),
  },
  'GlassSwipeActions, child': {
    'trailing': ({required on}) => on
        ? GlassSwipeActions(
            child: _child,
            trailing: heldActions,
          )
        : GlassSwipeActions(
            child: _child,
          ),
    'leading': ({required on}) => on
        ? GlassSwipeActions(
            child: _child,
            trailing: heldActions,
            leading: heldActions,
          )
        : GlassSwipeActions(
            child: _child,
            trailing: heldActions,
          ),
    'trailingFullSwipe': ({required on}) => GlassSwipeActions(
      child: _child,
      trailing: heldActions,
      trailingFullSwipe: on,
    ),
    'leadingFullSwipe': ({required on}) => GlassSwipeActions(
      child: _child,
      trailing: heldActions,
      leadingFullSwipe: on,
    ),
    'controller': ({required on}) => GlassSwipeActions(
      child: _child,
      trailing: heldActions,
      controller: on ? heldSwipe : null,
    ),
    'statesController': ({required on}) => GlassSwipeActions(
      child: _child,
      trailing: heldActions,
      statesController: on ? heldStates : null,
    ),
    'style': ({required on}) => GlassSwipeActions(
      child: _child,
      trailing: heldActions,
      style: on ? const GlassSwipeActionsStyle() : null,
    ),
  },
  'GlassSwitchRow, title': {
    'subtitle': ({required on}) => GlassSwitchRow(
      title: _child,
      value: true,
      onChanged: (_) {},
      subtitle: on ? heldOther : null,
    ),
    'leading': ({required on}) => GlassSwitchRow(
      title: _child,
      value: true,
      onChanged: (_) {},
      leading: on ? heldOther : null,
    ),
    'showsSeparator': ({required on}) => GlassSwitchRow(
      title: _child,
      value: true,
      onChanged: (_) {},
      showsSeparator: on ? true : null,
    ),
    'style': ({required on}) => GlassSwitchRow(
      title: _child,
      value: true,
      onChanged: (_) {},
      style: on ? const GlassListStyle() : null,
    ),
    'statesController': ({required on}) => GlassSwitchRow(
      title: _child,
      value: true,
      onChanged: (_) {},
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => GlassSwitchRow(
      title: _child,
      value: true,
      onChanged: (_) {},
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => GlassSwitchRow(
      title: _child,
      value: true,
      onChanged: (_) {},
      autofocus: on,
    ),
  },
  'GlassSwitchRow, subtitle': {
    'leading': ({required on}) => GlassSwitchRow(
      title: heldOther,
      value: true,
      onChanged: (_) {},
      subtitle: _child,
      leading: on ? heldOther : null,
    ),
    'showsSeparator': ({required on}) => GlassSwitchRow(
      title: heldOther,
      value: true,
      onChanged: (_) {},
      subtitle: _child,
      showsSeparator: on ? true : null,
    ),
    'style': ({required on}) => GlassSwitchRow(
      title: heldOther,
      value: true,
      onChanged: (_) {},
      subtitle: _child,
      style: on ? const GlassListStyle() : null,
    ),
    'statesController': ({required on}) => GlassSwitchRow(
      title: heldOther,
      value: true,
      onChanged: (_) {},
      subtitle: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => GlassSwitchRow(
      title: heldOther,
      value: true,
      onChanged: (_) {},
      subtitle: _child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => GlassSwitchRow(
      title: heldOther,
      value: true,
      onChanged: (_) {},
      subtitle: _child,
      autofocus: on,
    ),
  },
  'GlassSwitchRow, leading': {
    'subtitle': ({required on}) => GlassSwitchRow(
      title: heldOther,
      value: true,
      onChanged: (_) {},
      subtitle: on ? heldOther : null,
      leading: _child,
    ),
    'showsSeparator': ({required on}) => GlassSwitchRow(
      title: heldOther,
      value: true,
      onChanged: (_) {},
      leading: _child,
      showsSeparator: on ? true : null,
    ),
    'style': ({required on}) => GlassSwitchRow(
      title: heldOther,
      value: true,
      onChanged: (_) {},
      leading: _child,
      style: on ? const GlassListStyle() : null,
    ),
    'statesController': ({required on}) => GlassSwitchRow(
      title: heldOther,
      value: true,
      onChanged: (_) {},
      leading: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => GlassSwitchRow(
      title: heldOther,
      value: true,
      onChanged: (_) {},
      leading: _child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => GlassSwitchRow(
      title: heldOther,
      value: true,
      onChanged: (_) {},
      leading: _child,
      autofocus: on,
    ),
  },
  'GlassTabBar, bottomAccessory': {
    'style': ({required on}) => GlassTabBar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      style: on ? const GlassTabBarStyle() : null,
      bottomAccessory: _child,
    ),
    'statesController': ({required on}) => GlassTabBar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      statesController: on ? heldStates : null,
      bottomAccessory: _child,
    ),
    'focusNode': ({required on}) => GlassTabBar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      focusNode: on ? heldFocus : null,
      bottomAccessory: _child,
    ),
    'autofocus': ({required on}) => GlassTabBar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      autofocus: on,
      bottomAccessory: _child,
    ),
    'semanticLabel': ({required on}) => GlassTabBar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      semanticLabel: on ? 'other' : null,
      bottomAccessory: _child,
    ),
    'minimizeBehavior': ({required on}) => GlassTabBar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      minimizeBehavior: on
          ? GlassTabBarMinimizeBehavior.values.last
          : GlassTabBarMinimizeBehavior.values.first,
      bottomAccessory: _child,
    ),
    'trailing': ({required on}) => GlassTabBar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      bottomAccessory: _child,
      trailing: on ? GlassTabBarSearch(controller: heldSearch) : null,
    ),
  },
  'GlassTabBarItem, child': {
    'style': ({required on}) => GlassTabBarItem(
      details: const GlassTabBarItemDetails(
        index: 0,
        states: {},
        destination: GlassTabDestination(icon: heldOther, label: Text('a')),
        metrics: GlassTabBarMetrics.compact,
      ),
      style: on ? const GlassTabBarStyle() : null,
      child: _child,
    ),
  },
  'GlassTabScaffold, bottomAccessory': {
    'controller': ({required on}) => GlassTabScaffold(
      tabs: heldTabList,
      controller: on ? heldTabs : null,
      bottomAccessory: _child,
    ),
    'restorationId': ({required on}) => GlassTabScaffold(
      tabs: heldTabList,
      restorationId: on ? 'other' : null,
      bottomAccessory: _child,
    ),
    'search': ({required on}) => GlassTabScaffold(
      tabs: heldTabList,
      search: on ? GlassTabBarSearch(controller: heldSearch) : null,
      bottomAccessory: _child,
    ),
    'action': ({required on}) => GlassTabScaffold(
      tabs: heldTabList,
      bottomAccessory: _child,
      action: on ? heldAction : null,
    ),
    'sidebarStyle': ({required on}) => GlassTabScaffold(
      tabs: heldTabList,
      bottomAccessory: _child,
      sidebarStyle: on ? const GlassTabSidebarStyle() : null,
    ),
    'minimizeBehavior': ({required on}) => GlassTabScaffold(
      tabs: heldTabList,
      bottomAccessory: _child,
      minimizeBehavior: on
          ? GlassTabBarMinimizeBehavior.values.last
          : GlassTabBarMinimizeBehavior.values.first,
    ),
    'tabBarStyle': ({required on}) => GlassTabScaffold(
      tabs: heldTabList,
      bottomAccessory: _child,
      tabBarStyle: on ? const GlassTabBarStyle() : null,
    ),
    'tabBarSemanticLabel': ({required on}) => GlassTabScaffold(
      tabs: heldTabList,
      bottomAccessory: _child,
      tabBarSemanticLabel: on ? 'other' : null,
    ),
    'tabBarStatesController': ({required on}) => GlassTabScaffold(
      tabs: heldTabList,
      bottomAccessory: _child,
      tabBarStatesController: on ? heldStates : null,
    ),
    'tabBarFocusNode': ({required on}) => GlassTabScaffold(
      tabs: heldTabList,
      bottomAccessory: _child,
      tabBarFocusNode: on ? heldFocus : null,
    ),
    'backgroundColor': ({required on}) => GlassTabScaffold(
      tabs: heldTabList,
      bottomAccessory: _child,
      backgroundColor: on ? heldColor : null,
    ),
    'resizable': ({required on}) => GlassTabScaffold(
      tabs: heldTabList,
      bottomAccessory: _child,
      resizable: on,
    ),
    'layout': ({required on}) => on
        ? GlassTabScaffold(
            tabs: heldTabList,
            bottomAccessory: _child,
            layout: const GlassTabLayoutPolicy.automatic(railWidth: 90),
          )
        : GlassTabScaffold(
            tabs: heldTabList,
            bottomAccessory: _child,
          ),
    'shortcuts': ({required on}) => GlassTabScaffold(
      tabs: heldTabList,
      bottomAccessory: _child,
      shortcuts: on ? const {} : null,
    ),
  },
  'GlassTabSidebar, header': {
    'quietSelection': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      quietSelection: on,
      header: _child,
      onToggle: () {},
    ),
    'style': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      style: on ? const GlassTabSidebarStyle() : null,
      header: _child,
      onToggle: () {},
    ),
    'collapsedGroups': ({required on}) => on
        ? GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            collapsedGroups: const {'a'},
            header: _child,
            onToggle: () {},
          )
        : GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            header: _child,
            onToggle: () {},
          ),
    'onCollapsedGroupsChanged': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      onCollapsedGroupsChanged: on ? (_) {} : null,
      header: _child,
      onToggle: () {},
    ),
    'footer': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      header: _child,
      footer: on ? heldOther : null,
      onToggle: () {},
    ),
    'topBackground': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      header: _child,
      topBackground: on ? heldOther : null,
      onToggle: () {},
    ),
    'action': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      header: _child,
      action: on ? heldAction : null,
      onToggle: () {},
    ),
    'onToggle': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      header: _child,
      onToggle: on ? () {} : null,
    ),
    'toggleIcon': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      header: _child,
      onToggle: () {},
      toggleIcon: on ? heldOther : null,
    ),
    'toggleSemanticLabel': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      header: _child,
      onToggle: () {},
      toggleSemanticLabel: on ? 'other' : null,
    ),
    'toggleFocusNode': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      header: _child,
      onToggle: () {},
      toggleFocusNode: on ? heldFocus : null,
    ),
    'railWidth': ({required on}) => on
        ? GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            header: _child,
            onToggle: () {},
            railWidth: 1,
          )
        : GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            header: _child,
            onToggle: () {},
          ),
    'minWidth': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      header: _child,
      onToggle: () {},
      minWidth: on ? 1 : null,
    ),
    'panel': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      header: _child,
      onToggle: () {},
      panel: on ? GlassTabSidebarPanel.values.last : null,
    ),
    'besideContent': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      header: _child,
      onToggle: () {},
      besideContent: on,
    ),
  },
  'GlassTabSidebar, footer': {
    'quietSelection': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      quietSelection: on,
      footer: _child,
      onToggle: () {},
    ),
    'style': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      style: on ? const GlassTabSidebarStyle() : null,
      footer: _child,
      onToggle: () {},
    ),
    'collapsedGroups': ({required on}) => on
        ? GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            collapsedGroups: const {'a'},
            footer: _child,
            onToggle: () {},
          )
        : GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            footer: _child,
            onToggle: () {},
          ),
    'onCollapsedGroupsChanged': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      onCollapsedGroupsChanged: on ? (_) {} : null,
      footer: _child,
      onToggle: () {},
    ),
    'header': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      header: on ? heldOther : null,
      footer: _child,
      onToggle: () {},
    ),
    'topBackground': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      footer: _child,
      topBackground: on ? heldOther : null,
      onToggle: () {},
    ),
    'action': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      footer: _child,
      action: on ? heldAction : null,
      onToggle: () {},
    ),
    'onToggle': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      footer: _child,
      onToggle: on ? () {} : null,
    ),
    'toggleIcon': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      footer: _child,
      onToggle: () {},
      toggleIcon: on ? heldOther : null,
    ),
    'toggleSemanticLabel': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      footer: _child,
      onToggle: () {},
      toggleSemanticLabel: on ? 'other' : null,
    ),
    'toggleFocusNode': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      footer: _child,
      onToggle: () {},
      toggleFocusNode: on ? heldFocus : null,
    ),
    'railWidth': ({required on}) => on
        ? GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            footer: _child,
            onToggle: () {},
            railWidth: 1,
          )
        : GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            footer: _child,
            onToggle: () {},
          ),
    'minWidth': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      footer: _child,
      onToggle: () {},
      minWidth: on ? 1 : null,
    ),
    'panel': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      footer: _child,
      onToggle: () {},
      panel: on ? GlassTabSidebarPanel.values.last : null,
    ),
    'besideContent': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      footer: _child,
      onToggle: () {},
      besideContent: on,
    ),
  },
  'GlassTabSidebar, topBackground': {
    'quietSelection': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      quietSelection: on,
      topBackground: _child,
      onToggle: () {},
    ),
    'style': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      style: on ? const GlassTabSidebarStyle() : null,
      topBackground: _child,
      onToggle: () {},
    ),
    'collapsedGroups': ({required on}) => on
        ? GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            collapsedGroups: const {'a'},
            topBackground: _child,
            onToggle: () {},
          )
        : GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            topBackground: _child,
            onToggle: () {},
          ),
    'onCollapsedGroupsChanged': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      onCollapsedGroupsChanged: on ? (_) {} : null,
      topBackground: _child,
      onToggle: () {},
    ),
    'header': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      header: on ? heldOther : null,
      topBackground: _child,
      onToggle: () {},
    ),
    'footer': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      footer: on ? heldOther : null,
      topBackground: _child,
      onToggle: () {},
    ),
    'action': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      topBackground: _child,
      action: on ? heldAction : null,
      onToggle: () {},
    ),
    'onToggle': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      topBackground: _child,
      onToggle: on ? () {} : null,
    ),
    'toggleIcon': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      topBackground: _child,
      onToggle: () {},
      toggleIcon: on ? heldOther : null,
    ),
    'toggleSemanticLabel': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      topBackground: _child,
      onToggle: () {},
      toggleSemanticLabel: on ? 'other' : null,
    ),
    'toggleFocusNode': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      topBackground: _child,
      onToggle: () {},
      toggleFocusNode: on ? heldFocus : null,
    ),
    'railWidth': ({required on}) => on
        ? GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            topBackground: _child,
            onToggle: () {},
            railWidth: 1,
          )
        : GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            topBackground: _child,
            onToggle: () {},
          ),
    'minWidth': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      topBackground: _child,
      onToggle: () {},
      minWidth: on ? 1 : null,
    ),
    'panel': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      topBackground: _child,
      onToggle: () {},
      panel: on ? GlassTabSidebarPanel.values.last : null,
    ),
    'besideContent': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      topBackground: _child,
      onToggle: () {},
      besideContent: on,
    ),
  },
  'GlassTabSidebar, toggleIcon': {
    'quietSelection': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      quietSelection: on,
      onToggle: () {},
      toggleIcon: _child,
    ),
    'style': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      style: on ? const GlassTabSidebarStyle() : null,
      onToggle: () {},
      toggleIcon: _child,
    ),
    'collapsedGroups': ({required on}) => on
        ? GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            collapsedGroups: const {'a'},
            onToggle: () {},
            toggleIcon: _child,
          )
        : GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            onToggle: () {},
            toggleIcon: _child,
          ),
    'onCollapsedGroupsChanged': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      onCollapsedGroupsChanged: on ? (_) {} : null,
      onToggle: () {},
      toggleIcon: _child,
    ),
    'header': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      header: on ? heldOther : null,
      onToggle: () {},
      toggleIcon: _child,
    ),
    'footer': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      footer: on ? heldOther : null,
      onToggle: () {},
      toggleIcon: _child,
    ),
    'topBackground': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      topBackground: on ? heldOther : null,
      onToggle: () {},
      toggleIcon: _child,
    ),
    'action': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      action: on ? heldAction : null,
      onToggle: () {},
      toggleIcon: _child,
    ),
    'toggleSemanticLabel': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      onToggle: () {},
      toggleIcon: _child,
      toggleSemanticLabel: on ? 'other' : null,
    ),
    'toggleFocusNode': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      onToggle: () {},
      toggleIcon: _child,
      toggleFocusNode: on ? heldFocus : null,
    ),
    'railWidth': ({required on}) => on
        ? GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            onToggle: () {},
            toggleIcon: _child,
            railWidth: 1,
          )
        : GlassTabSidebar(
            destinations: heldDestinations,
            selectedIndex: 1,
            onDestinationSelected: (_) {},
            onToggle: () {},
            toggleIcon: _child,
          ),
    'minWidth': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      onToggle: () {},
      toggleIcon: _child,
      minWidth: on ? 1 : null,
    ),
    'panel': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      onToggle: () {},
      toggleIcon: _child,
      panel: on ? GlassTabSidebarPanel.values.last : null,
    ),
    'besideContent': ({required on}) => GlassTabSidebar(
      destinations: heldDestinations,
      selectedIndex: 1,
      onDestinationSelected: (_) {},
      onToggle: () {},
      toggleIcon: _child,
      besideContent: on,
    ),
  },
  'GlassTextField, prefix': {
    'controller': ({required on}) => GlassTextField(
      controller: on ? heldText : null,
      prefix: _child,
    ),
    'autovalidateMode': ({required on}) => GlassTextField(
      autovalidateMode: on ? AutovalidateMode.always : null,
      prefix: _child,
    ),
    'focusNode': ({required on}) => GlassTextField(
      focusNode: on ? heldFocus : null,
      prefix: _child,
    ),
    'labelText': ({required on}) => GlassTextField(
      labelText: on ? 'other' : null,
      prefix: _child,
    ),
    'placeholder': ({required on}) => GlassTextField(
      placeholder: on ? 'other' : null,
      prefix: _child,
    ),
    'helperText': ({required on}) => GlassTextField(
      helperText: on ? 'other' : null,
      prefix: _child,
    ),
    'errorText': ({required on}) => GlassTextField(
      errorText: on ? 'other' : null,
      prefix: _child,
    ),
    'suffix': ({required on}) => GlassTextField(
      prefix: _child,
      suffix: on ? heldOther : null,
    ),
    'clearButtonMode': ({required on}) => GlassTextField(
      prefix: _child,
      clearButtonMode: on
          ? GlassClearButtonMode.values.last
          : GlassClearButtonMode.values.first,
    ),
    'clearSemanticLabel': ({required on}) => GlassTextField(
      prefix: _child,
      clearSemanticLabel: on ? 'other' : null,
    ),
    'obscureText': ({required on}) => GlassTextField(
      prefix: _child,
      obscureText: on,
    ),
    'maxLines': ({required on}) => GlassTextField(
      prefix: _child,
      maxLines: on ? 1 : null,
    ),
    'minLines': ({required on}) => GlassTextField(
      prefix: _child,
      minLines: on ? 1 : null,
    ),
    'maxLength': ({required on}) => GlassTextField(
      prefix: _child,
      maxLength: on ? 1 : null,
    ),
    'textAlign': ({required on}) => GlassTextField(
      prefix: _child,
      textAlign: on ? TextAlign.values.last : TextAlign.values.first,
    ),
    'scrollPhysics': ({required on}) => GlassTextField(
      prefix: _child,
      scrollPhysics: on ? const ClampingScrollPhysics() : null,
    ),
    'scrollController': ({required on}) => GlassTextField(
      prefix: _child,
      scrollController: on ? heldScroll : null,
    ),
    'keyboardType': ({required on}) => GlassTextField(
      prefix: _child,
      keyboardType: on ? TextInputType.number : null,
    ),
    'textInputAction': ({required on}) => GlassTextField(
      prefix: _child,
      textInputAction: on ? TextInputAction.values.last : null,
    ),
    'textCapitalization': ({required on}) => GlassTextField(
      prefix: _child,
      textCapitalization: on
          ? TextCapitalization.values.last
          : TextCapitalization.values.first,
    ),
    'autocorrect': ({required on}) => GlassTextField(
      prefix: _child,
      autocorrect: on,
    ),
    'enableSuggestions': ({required on}) => GlassTextField(
      prefix: _child,
      enableSuggestions: on,
    ),
    'autofillHints': ({required on}) => GlassTextField(
      prefix: _child,
      autofillHints: on ? const ['name'] : null,
    ),
    'inputFormatters': ({required on}) => GlassTextField(
      prefix: _child,
      inputFormatters: on ? [FilteringTextInputFormatter.digitsOnly] : null,
    ),
    'keyboardAppearance': ({required on}) => GlassTextField(
      prefix: _child,
      keyboardAppearance: on ? Brightness.values.last : null,
    ),
    'smartDashesType': ({required on}) => GlassTextField(
      prefix: _child,
      smartDashesType: on ? SmartDashesType.values.last : null,
    ),
    'smartQuotesType': ({required on}) => GlassTextField(
      prefix: _child,
      smartQuotesType: on ? SmartQuotesType.values.last : null,
    ),
    'spellCheckConfiguration': ({required on}) => GlassTextField(
      prefix: _child,
      spellCheckConfiguration: on
          ? const SpellCheckConfiguration.disabled()
          : null,
    ),
    'undoController': ({required on}) => GlassTextField(
      prefix: _child,
      undoController: on ? heldUndo : null,
    ),
    'obscuringCharacter': ({required on}) => on
        ? GlassTextField(
            prefix: _child,
            obscuringCharacter: '*',
          )
        : GlassTextField(
            prefix: _child,
          ),
    'maxLengthEnforcement': ({required on}) => GlassTextField(
      prefix: _child,
      maxLengthEnforcement: on ? MaxLengthEnforcement.values.last : null,
    ),
    'contentInsertionConfiguration': ({required on}) => GlassTextField(
      prefix: _child,
      contentInsertionConfiguration: on ? heldContent : null,
    ),
    'enableIMEPersonalizedLearning': ({required on}) => GlassTextField(
      prefix: _child,
      enableIMEPersonalizedLearning: on,
    ),
    'hintLocales': ({required on}) => GlassTextField(
      prefix: _child,
      hintLocales: on ? const [Locale('ja')] : null,
    ),
    'enableInteractiveSelection': ({required on}) => GlassTextField(
      prefix: _child,
      enableInteractiveSelection: on,
    ),
    'showCursor': ({required on}) => GlassTextField(
      prefix: _child,
      showCursor: on ? true : null,
    ),
    'scrollPadding': ({required on}) => on
        ? GlassTextField(
            prefix: _child,
            scrollPadding: const EdgeInsets.all(3),
          )
        : GlassTextField(
            prefix: _child,
          ),
    'selectionControls': ({required on}) => GlassTextField(
      prefix: _child,
      selectionControls: on ? heldControls : null,
    ),
    'cursorWidth': ({required on}) => on
        ? GlassTextField(
            prefix: _child,
            cursorWidth: 1,
          )
        : GlassTextField(
            prefix: _child,
          ),
    'cursorRadius': ({required on}) => GlassTextField(
      prefix: _child,
      cursorRadius: on ? const Radius.circular(4) : null,
    ),
    'mouseCursor': ({required on}) => GlassTextField(
      prefix: _child,
      mouseCursor: on ? SystemMouseCursors.click : null,
    ),
    'onChanged': ({required on}) => GlassTextField(
      prefix: _child,
      onChanged: on ? (_) {} : null,
    ),
    'onEditingComplete': ({required on}) => GlassTextField(
      prefix: _child,
      onEditingComplete: on ? () {} : null,
    ),
    'onSubmitted': ({required on}) => GlassTextField(
      prefix: _child,
      onSubmitted: on ? (_) {} : null,
    ),
    'onTapOutside': ({required on}) => GlassTextField(
      prefix: _child,
      onTapOutside: on ? (_) {} : null,
    ),
    'onTap': ({required on}) => GlassTextField(
      prefix: _child,
      onTap: on ? () {} : null,
    ),
    'enabled': ({required on}) => GlassTextField(
      prefix: _child,
      enabled: on,
    ),
    'readOnly': ({required on}) => GlassTextField(
      prefix: _child,
      readOnly: on,
    ),
    'autofocus': ({required on}) => GlassTextField(
      prefix: _child,
      autofocus: on,
    ),
    'style': ({required on}) => GlassTextField(
      prefix: _child,
      style: on ? const GlassTextFieldStyle() : null,
    ),
    'semanticLabel': ({required on}) => GlassTextField(
      prefix: _child,
      semanticLabel: on ? 'other' : null,
    ),
    'restorationId': ({required on}) => GlassTextField(
      prefix: _child,
      restorationId: on ? 'other' : null,
    ),
    'statesController': ({required on}) => GlassTextField(
      prefix: _child,
      statesController: on ? heldStates : null,
    ),
  },
  'GlassTextField, suffix': {
    'controller': ({required on}) => GlassTextField(
      controller: on ? heldText : null,
      suffix: _child,
    ),
    'autovalidateMode': ({required on}) => GlassTextField(
      autovalidateMode: on ? AutovalidateMode.always : null,
      suffix: _child,
    ),
    'focusNode': ({required on}) => GlassTextField(
      focusNode: on ? heldFocus : null,
      suffix: _child,
    ),
    'labelText': ({required on}) => GlassTextField(
      labelText: on ? 'other' : null,
      suffix: _child,
    ),
    'placeholder': ({required on}) => GlassTextField(
      placeholder: on ? 'other' : null,
      suffix: _child,
    ),
    'helperText': ({required on}) => GlassTextField(
      helperText: on ? 'other' : null,
      suffix: _child,
    ),
    'errorText': ({required on}) => GlassTextField(
      errorText: on ? 'other' : null,
      suffix: _child,
    ),
    'prefix': ({required on}) => GlassTextField(
      prefix: on ? heldOther : null,
      suffix: _child,
    ),
    'clearButtonMode': ({required on}) => GlassTextField(
      suffix: _child,
      clearButtonMode: on
          ? GlassClearButtonMode.values.last
          : GlassClearButtonMode.values.first,
    ),
    'clearSemanticLabel': ({required on}) => GlassTextField(
      suffix: _child,
      clearSemanticLabel: on ? 'other' : null,
    ),
    'obscureText': ({required on}) => GlassTextField(
      suffix: _child,
      obscureText: on,
    ),
    'maxLines': ({required on}) => GlassTextField(
      suffix: _child,
      maxLines: on ? 1 : null,
    ),
    'minLines': ({required on}) => GlassTextField(
      suffix: _child,
      minLines: on ? 1 : null,
    ),
    'maxLength': ({required on}) => GlassTextField(
      suffix: _child,
      maxLength: on ? 1 : null,
    ),
    'textAlign': ({required on}) => GlassTextField(
      suffix: _child,
      textAlign: on ? TextAlign.values.last : TextAlign.values.first,
    ),
    'scrollPhysics': ({required on}) => GlassTextField(
      suffix: _child,
      scrollPhysics: on ? const ClampingScrollPhysics() : null,
    ),
    'scrollController': ({required on}) => GlassTextField(
      suffix: _child,
      scrollController: on ? heldScroll : null,
    ),
    'keyboardType': ({required on}) => GlassTextField(
      suffix: _child,
      keyboardType: on ? TextInputType.number : null,
    ),
    'textInputAction': ({required on}) => GlassTextField(
      suffix: _child,
      textInputAction: on ? TextInputAction.values.last : null,
    ),
    'textCapitalization': ({required on}) => GlassTextField(
      suffix: _child,
      textCapitalization: on
          ? TextCapitalization.values.last
          : TextCapitalization.values.first,
    ),
    'autocorrect': ({required on}) => GlassTextField(
      suffix: _child,
      autocorrect: on,
    ),
    'enableSuggestions': ({required on}) => GlassTextField(
      suffix: _child,
      enableSuggestions: on,
    ),
    'autofillHints': ({required on}) => GlassTextField(
      suffix: _child,
      autofillHints: on ? const ['name'] : null,
    ),
    'inputFormatters': ({required on}) => GlassTextField(
      suffix: _child,
      inputFormatters: on ? [FilteringTextInputFormatter.digitsOnly] : null,
    ),
    'keyboardAppearance': ({required on}) => GlassTextField(
      suffix: _child,
      keyboardAppearance: on ? Brightness.values.last : null,
    ),
    'smartDashesType': ({required on}) => GlassTextField(
      suffix: _child,
      smartDashesType: on ? SmartDashesType.values.last : null,
    ),
    'smartQuotesType': ({required on}) => GlassTextField(
      suffix: _child,
      smartQuotesType: on ? SmartQuotesType.values.last : null,
    ),
    'spellCheckConfiguration': ({required on}) => GlassTextField(
      suffix: _child,
      spellCheckConfiguration: on
          ? const SpellCheckConfiguration.disabled()
          : null,
    ),
    'undoController': ({required on}) => GlassTextField(
      suffix: _child,
      undoController: on ? heldUndo : null,
    ),
    'obscuringCharacter': ({required on}) => on
        ? GlassTextField(
            suffix: _child,
            obscuringCharacter: '*',
          )
        : GlassTextField(
            suffix: _child,
          ),
    'maxLengthEnforcement': ({required on}) => GlassTextField(
      suffix: _child,
      maxLengthEnforcement: on ? MaxLengthEnforcement.values.last : null,
    ),
    'contentInsertionConfiguration': ({required on}) => GlassTextField(
      suffix: _child,
      contentInsertionConfiguration: on ? heldContent : null,
    ),
    'enableIMEPersonalizedLearning': ({required on}) => GlassTextField(
      suffix: _child,
      enableIMEPersonalizedLearning: on,
    ),
    'hintLocales': ({required on}) => GlassTextField(
      suffix: _child,
      hintLocales: on ? const [Locale('ja')] : null,
    ),
    'enableInteractiveSelection': ({required on}) => GlassTextField(
      suffix: _child,
      enableInteractiveSelection: on,
    ),
    'showCursor': ({required on}) => GlassTextField(
      suffix: _child,
      showCursor: on ? true : null,
    ),
    'scrollPadding': ({required on}) => on
        ? GlassTextField(
            suffix: _child,
            scrollPadding: const EdgeInsets.all(3),
          )
        : GlassTextField(
            suffix: _child,
          ),
    'selectionControls': ({required on}) => GlassTextField(
      suffix: _child,
      selectionControls: on ? heldControls : null,
    ),
    'cursorWidth': ({required on}) => on
        ? GlassTextField(
            suffix: _child,
            cursorWidth: 1,
          )
        : GlassTextField(
            suffix: _child,
          ),
    'cursorRadius': ({required on}) => GlassTextField(
      suffix: _child,
      cursorRadius: on ? const Radius.circular(4) : null,
    ),
    'mouseCursor': ({required on}) => GlassTextField(
      suffix: _child,
      mouseCursor: on ? SystemMouseCursors.click : null,
    ),
    'onChanged': ({required on}) => GlassTextField(
      suffix: _child,
      onChanged: on ? (_) {} : null,
    ),
    'onEditingComplete': ({required on}) => GlassTextField(
      suffix: _child,
      onEditingComplete: on ? () {} : null,
    ),
    'onSubmitted': ({required on}) => GlassTextField(
      suffix: _child,
      onSubmitted: on ? (_) {} : null,
    ),
    'onTapOutside': ({required on}) => GlassTextField(
      suffix: _child,
      onTapOutside: on ? (_) {} : null,
    ),
    'onTap': ({required on}) => GlassTextField(
      suffix: _child,
      onTap: on ? () {} : null,
    ),
    'enabled': ({required on}) => GlassTextField(
      suffix: _child,
      enabled: on,
    ),
    'readOnly': ({required on}) => GlassTextField(
      suffix: _child,
      readOnly: on,
    ),
    'autofocus': ({required on}) => GlassTextField(
      suffix: _child,
      autofocus: on,
    ),
    'style': ({required on}) => GlassTextField(
      suffix: _child,
      style: on ? const GlassTextFieldStyle() : null,
    ),
    'semanticLabel': ({required on}) => GlassTextField(
      suffix: _child,
      semanticLabel: on ? 'other' : null,
    ),
    'restorationId': ({required on}) => GlassTextField(
      suffix: _child,
      restorationId: on ? 'other' : null,
    ),
    'statesController': ({required on}) => GlassTextField(
      suffix: _child,
      statesController: on ? heldStates : null,
    ),
  },
  'GlassTextFieldRow, field': {
    'leading': ({required on}) => GlassTextFieldRow(
      field: _child,
      leading: on ? heldOther : null,
    ),
    'showsSeparator': ({required on}) => GlassTextFieldRow(
      field: _child,
      showsSeparator: on ? true : null,
    ),
    'style': ({required on}) => GlassTextFieldRow(
      field: _child,
      style: on ? const GlassListStyle() : null,
    ),
  },
  'GlassTextFieldRow, leading': {
    'showsSeparator': ({required on}) => GlassTextFieldRow(
      field: heldOther,
      leading: _child,
      showsSeparator: on ? true : null,
    ),
    'style': ({required on}) => GlassTextFieldRow(
      field: heldOther,
      leading: _child,
      style: on ? const GlassListStyle() : null,
    ),
  },
  'GlassToast, title': {
    'icon': ({required on}) => GlassToast(
      title: _child,
      icon: on ? heldOther : null,
    ),
    'subtitle': ({required on}) => GlassToast(
      title: _child,
      subtitle: on ? heldOther : null,
    ),
    'action': ({required on}) => GlassToast(
      title: _child,
      action: on ? heldOther : null,
    ),
    'style': ({required on}) => GlassToast(
      title: _child,
      style: on ? const GlassToastStyle() : null,
    ),
  },
  'GlassToast, icon': {
    'subtitle': ({required on}) => GlassToast(
      title: heldOther,
      icon: _child,
      subtitle: on ? heldOther : null,
    ),
    'action': ({required on}) => GlassToast(
      title: heldOther,
      icon: _child,
      action: on ? heldOther : null,
    ),
    'style': ({required on}) => GlassToast(
      title: heldOther,
      icon: _child,
      style: on ? const GlassToastStyle() : null,
    ),
  },
  'GlassToast, subtitle': {
    'icon': ({required on}) => GlassToast(
      title: heldOther,
      icon: on ? heldOther : null,
      subtitle: _child,
    ),
    'action': ({required on}) => GlassToast(
      title: heldOther,
      subtitle: _child,
      action: on ? heldOther : null,
    ),
    'style': ({required on}) => GlassToast(
      title: heldOther,
      subtitle: _child,
      style: on ? const GlassToastStyle() : null,
    ),
  },
  'GlassToast, action': {
    'icon': ({required on}) => GlassToast(
      title: heldOther,
      icon: on ? heldOther : null,
      action: _child,
    ),
    'subtitle': ({required on}) => GlassToast(
      title: heldOther,
      subtitle: on ? heldOther : null,
      action: _child,
    ),
    'style': ({required on}) => GlassToast(
      title: heldOther,
      action: _child,
      style: on ? const GlassToastStyle() : null,
    ),
  },
  'GlassToastBackground, child': {
    'style': ({required on}) => GlassToastBackground(
      details: const GlassToastDetails(
        title: heldOther,
        metrics: GlassToastMetrics(),
        style: GlassToastStyle(),
      ),
      child: _child,
      style: on ? const GlassToastStyle() : null,
    ),
  },
  'GlassToaster, child': {
    'alignment': ({required on}) => on
        ? GlassToaster(
            child: _child,
            alignment: Alignment.topLeft,
          )
        : GlassToaster(
            child: _child,
          ),
    'maxShown': ({required on}) => on
        ? GlassToaster(
            child: _child,
            maxShown: 1,
          )
        : GlassToaster(
            child: _child,
          ),
  },
  'GlassTooltip, child': {
    'enabled': ({required on}) => GlassTooltip(
      message: 'other',
      child: _child,
      enabled: on,
    ),
    'style': ({required on}) => GlassTooltip(
      message: 'other',
      child: _child,
      style: on ? const GlassTooltipStyle() : null,
    ),
    'configurationAt': ({required on}) => GlassTooltip(
      message: 'other',
      child: _child,
      configurationAt: on
          ? (_) => const GlassTooltipConfiguration('other')
          : null,
    ),
  },
  'GlassVibrantFill, child': {
    'vibrancy': ({required on}) => GlassVibrantFill(
      color: heldColor,
      vibrancy: on ? const GlassVibrancy(light: 1, dark: 1) : null,
      child: _child,
    ),
    'strength': ({required on}) => GlassVibrantFill(
      color: heldColor,
      strength: on ? heldHalf : null,
      child: _child,
    ),
  },
  'GlassZoomSource, child': {
    'borderRadius': ({required on}) => on
        ? GlassZoomSource(
            source: heldSource,
            child: _child,
            borderRadius: BorderRadius.zero,
          )
        : GlassZoomSource(
            source: heldSource,
            child: _child,
          ),
    'backgroundColor': ({required on}) => GlassZoomSource(
      source: heldSource,
      child: _child,
      backgroundColor: on ? heldColor : null,
    ),
    'isPreview': ({required on}) => GlassZoomSource(
      source: heldSource,
      child: _child,
      isPreview: on,
    ),
    'openRoute': ({required on}) => GlassZoomSource(
      source: heldSource,
      child: _child,
      openRoute: on ? _route : null,
    ),
  },
  'Matched, child': {
    'namespace': ({required on}) => Matched(
      id: 'other',
      namespace: on ? heldNamespace : null,
      child: _child,
    ),
    'role': ({required on}) => Matched(
      id: 'other',
      role: on ? MatchRole.values.last : MatchRole.values.first,
      child: _child,
    ),
    'policy': ({required on}) => on
        ? Matched(
            id: 'other',
            policy: const MatchPolicy(
              animation: RectAnimation.all(Spring.bouncy),
            ),
            child: _child,
          )
        : Matched(
            id: 'other',
            child: _child,
          ),
    'borderRadius': ({required on}) => on
        ? Matched(
            id: 'other',
            borderRadius: const BorderRadius.all(Radius.circular(8)),
            child: _child,
          )
        : Matched(
            id: 'other',
            child: _child,
          ),
    'participant': ({required on}) => Matched(
      id: 'other',
      participant: on ? heldParticipant : null,
      child: _child,
    ),
    'hitPolicy': ({required on}) => Matched(
      id: 'other',
      hitPolicy: on
          ? MotionHitPolicy.values.last
          : MotionHitPolicy.values.first,
      child: _child,
    ),
    'semanticsPolicy': ({required on}) => Matched(
      id: 'other',
      semanticsPolicy: on
          ? MotionSemanticsPolicy.values.last
          : MotionSemanticsPolicy.values.first,
      child: _child,
    ),
  },
  'MotionContentTransition, child': {
    'transition': ({required on}) => on
        ? MotionContentTransition(
            child: _child,
            transition: const ContentTransition.fade(),
          )
        : MotionContentTransition(
            child: _child,
          ),
    'animation': ({required on}) => on
        ? MotionContentTransition(
            child: _child,
            animation: Spring.smooth,
          )
        : MotionContentTransition(
            child: _child,
          ),
    'alignment': ({required on}) => on
        ? MotionContentTransition(
            child: _child,
            alignment: Alignment.topLeft,
          )
        : MotionContentTransition(
            child: _child,
          ),
    'clipBehavior': ({required on}) => on
        ? MotionContentTransition(
            child: _child,
            clipBehavior: Clip.hardEdge,
          )
        : MotionContentTransition(
            child: _child,
          ),
    'hitPolicy': ({required on}) => MotionContentTransition(
      child: _child,
      hitPolicy: on
          ? MotionHitPolicy.values.last
          : MotionHitPolicy.values.first,
    ),
    'semanticsPolicy': ({required on}) => MotionContentTransition(
      child: _child,
      semanticsPolicy: on
          ? MotionSemanticsPolicy.values.last
          : MotionSemanticsPolicy.values.first,
    ),
  },
  'MotionDragSource, child': {
    'carries': ({required on}) => MotionDragSource(
      item: 'a',
      child: _child,
      carries: on ? () => const ['a', 'b'] : null,
    ),
    'operations': ({required on}) => on
        ? MotionDragSource(
            item: 'a',
            child: _child,
            operations: const {MotionDragOperation.copy},
          )
        : MotionDragSource(
            item: 'a',
            child: _child,
          ),
    'previewBuilder': ({required on}) => MotionDragSource(
      item: 'a',
      child: _child,
      previewBuilder: on ? (_) => heldOther : null,
    ),
    'borderRadius': ({required on}) => MotionDragSource(
      item: 'a',
      child: _child,
      borderRadius: on ? BorderRadius.zero : null,
    ),
    'enabled': ({required on}) => MotionDragSource(
      item: 'a',
      child: _child,
      enabled: on,
    ),
  },
  'MotionDropTarget, child': {
    'onDrop': ({required on}) => MotionDropTarget(
      child: _child,
      onDrop: on ? (_) {} : null,
    ),
    'semanticLabel': ({required on}) => MotionDropTarget(
      child: _child,
      semanticLabel: on ? 'other' : null,
    ),
    'accepts': ({required on}) => MotionDropTarget(
      child: _child,
      accepts: on ? (_) => false : null,
    ),
    'onSpringLoad': ({required on}) => MotionDropTarget(
      child: _child,
      onSpringLoad: on ? () {} : null,
    ),
    'borderRadius': ({required on}) => on
        ? MotionDropTarget(
            child: _child,
            borderRadius: BorderRadius.zero,
          )
        : MotionDropTarget(
            child: _child,
          ),
    'reach': ({required on}) => on
        ? MotionDropTarget(
            child: _child,
            reach: const EdgeInsets.all(3),
          )
        : MotionDropTarget(
            child: _child,
          ),
  },
  'MotionHapticScope, child': {
    'enabled': ({required on}) => MotionHapticScope(
      child: _child,
      enabled: on,
    ),
    'player': ({required on}) => MotionHapticScope(
      child: _child,
      player: on ? const FlutterHapticPlayer() : null,
    ),
    'defaultPlayer': ({required on}) => MotionHapticScope(
      child: _child,
      defaultPlayer: on ? const FlutterHapticPlayer() : null,
    ),
  },
  'MotionIdle, child': {
    'active': ({required on}) => MotionIdle(
      keyframes: heldKeyframes,
      active: on,
      child: _child,
    ),
    'alignment': ({required on}) => on
        ? MotionIdle(
            keyframes: heldKeyframes,
            alignment: Alignment.topLeft,
            child: _child,
          )
        : MotionIdle(
            keyframes: heldKeyframes,
            child: _child,
          ),
  },
  'MotionLayout, children': {
    'onLayout': ({required on}) => MotionLayout(
      layoutBuilder: (_, children) => Column(children: children),
      children: const [_child],
      onLayout: on ? (_) {} : null,
    ),
    'hitPolicy': ({required on}) => MotionLayout(
      layoutBuilder: (_, children) => Column(children: children),
      children: const [_child],
      hitPolicy: on
          ? MotionHitPolicy.values.last
          : MotionHitPolicy.values.first,
    ),
    'semanticsPolicy': ({required on}) => MotionLayout(
      layoutBuilder: (_, children) => Column(children: children),
      children: const [_child],
      semanticsPolicy: on
          ? MotionSemanticsPolicy.values.last
          : MotionSemanticsPolicy.values.first,
    ),
    'still': ({required on}) => on
        ? MotionLayout(
            layoutBuilder: (_, children) => Column(children: children),
            children: const [_child],
            still: {const ValueKey('a')},
          )
        : MotionLayout(
            layoutBuilder: (_, children) => Column(children: children),
            children: const [_child],
          ),
    'raised': ({required on}) => MotionLayout(
      layoutBuilder: (_, children) => Column(children: children),
      children: const [_child],
      raised: on ? 'other' : null,
    ),
  },
  'MotionPosed, child': {
    'from': ({required on}) => MotionPosed(
      pose: const MotionPose(opacity: 0.5),
      from: on ? const MotionPose(opacity: 0.5) : null,
      child: _child,
    ),
    'animation': ({required on}) => on
        ? MotionPosed(
            pose: const MotionPose(opacity: 0.5),
            animation: Spring.smooth,
            child: _child,
          )
        : MotionPosed(
            pose: const MotionPose(opacity: 0.5),
            child: _child,
          ),
    'delay': ({required on}) => on
        ? MotionPosed(
            pose: const MotionPose(opacity: 0.5),
            delay: 1,
            child: _child,
          )
        : MotionPosed(
            pose: const MotionPose(opacity: 0.5),
            child: _child,
          ),
    'alignment': ({required on}) => on
        ? MotionPosed(
            pose: const MotionPose(opacity: 0.5),
            alignment: Alignment.topLeft,
            child: _child,
          )
        : MotionPosed(
            pose: const MotionPose(opacity: 0.5),
            child: _child,
          ),
    'hitPolicy': ({required on}) => MotionPosed(
      pose: const MotionPose(opacity: 0.5),
      hitPolicy: on
          ? MotionHitPolicy.values.last
          : MotionHitPolicy.values.first,
      child: _child,
    ),
    'semanticsPolicy': ({required on}) => MotionPosed(
      pose: const MotionPose(opacity: 0.5),
      semanticsPolicy: on
          ? MotionSemanticsPolicy.values.last
          : MotionSemanticsPolicy.values.first,
      child: _child,
    ),
    'onEnd': ({required on}) => MotionPosed(
      pose: const MotionPose(opacity: 0.5),
      onEnd: on ? () {} : null,
      child: _child,
    ),
  },
  'MotionReaction.keyframes, child': {
    'when': ({required on}) => MotionReaction.keyframes(
      trigger: 0,
      keyframes: heldKeyframes,
      when: on ? (_, _) => true : null,
      child: _child,
    ),
    'haptic': ({required on}) => MotionReaction.keyframes(
      trigger: 0,
      keyframes: heldKeyframes,
      haptic: on ? MotionHaptic.values.last : null,
      child: _child,
    ),
    'alignment': ({required on}) => on
        ? MotionReaction.keyframes(
            trigger: 0,
            keyframes: heldKeyframes,
            alignment: Alignment.topLeft,
            child: _child,
          )
        : MotionReaction.keyframes(
            trigger: 0,
            keyframes: heldKeyframes,
            child: _child,
          ),
  },
  'MotionReaction, child': {
    'when': ({required on}) => MotionReaction(
      trigger: 0,
      effect: const BounceSymbolEffect(),
      when: on ? (_, _) => true : null,
      child: _child,
    ),
    'haptic': ({required on}) => MotionReaction(
      trigger: 0,
      effect: const BounceSymbolEffect(),
      haptic: on ? MotionHaptic.values.last : null,
      child: _child,
    ),
    'alignment': ({required on}) => on
        ? MotionReaction(
            trigger: 0,
            effect: const BounceSymbolEffect(),
            alignment: Alignment.topLeft,
            child: _child,
          )
        : MotionReaction(
            trigger: 0,
            effect: const BounceSymbolEffect(),
            child: _child,
          ),
  },
  'MotionScrollPosed, child': {
    'axis': ({required on}) => MotionScrollPosed(
      poseAt: (_) => MotionPose.identity,
      axis: on ? Axis.values.last : null,
      child: _child,
    ),
    'alignment': ({required on}) => on
        ? MotionScrollPosed(
            poseAt: (_) => MotionPose.identity,
            alignment: Alignment.topLeft,
            child: _child,
          )
        : MotionScrollPosed(
            poseAt: (_) => MotionPose.identity,
            child: _child,
          ),
  },
  'MotionSize, child': {
    'animation': ({required on}) => on
        ? MotionSize(
            animation: Spring.smooth,
            child: _child,
          )
        : MotionSize(
            child: _child,
          ),
    'alignment': ({required on}) => on
        ? MotionSize(
            alignment: Alignment.topLeft,
            child: _child,
          )
        : MotionSize(
            child: _child,
          ),
    'clipBehavior': ({required on}) => on
        ? MotionSize(
            clipBehavior: Clip.hardEdge,
            child: _child,
          )
        : MotionSize(
            child: _child,
          ),
  },
  'MotionSourceBox, child': {
    'borderRadius': ({required on}) => on
        ? MotionSourceBox(
            source: heldSource,
            borderRadius: BorderRadius.zero,
            child: _child,
          )
        : MotionSourceBox(
            source: heldSource,
            child: _child,
          ),
    'measureBorderRadius': ({required on}) => MotionSourceBox(
      source: heldSource,
      measureBorderRadius: on ? (_) => BorderRadius.zero : null,
      child: _child,
    ),
  },
  'MotionSpringLoading, child': {
    'accepts': ({required on}) => MotionSpringLoading(
      child: _child,
      accepts: on ? (_) => false : null,
    ),
    'enabled': ({required on}) => MotionSpringLoading(
      child: _child,
      enabled: on,
    ),
  },
  'MotionTraitsOverride, child': {
    'reduceMotion': ({required on}) => MotionTraitsOverride(
      child: _child,
      reduceMotion: on ? true : null,
    ),
    'prefersCrossFade': ({required on}) => MotionTraitsOverride(
      child: _child,
      prefersCrossFade: on ? true : null,
    ),
  },
  'MotionTransition, child': {
    'offset': ({required on}) => MotionTransition(
      offset: on ? heldOffset : null,
      child: _child,
    ),
    'translateX': ({required on}) => MotionTransition(
      translateX: on ? heldHalf : null,
      child: _child,
    ),
    'translateY': ({required on}) => MotionTransition(
      translateY: on ? heldHalf : null,
      child: _child,
    ),
    'scale': ({required on}) => MotionTransition(
      scale: on ? heldHalf : null,
      child: _child,
    ),
    'scaleX': ({required on}) => MotionTransition(
      scaleX: on ? heldHalf : null,
      child: _child,
    ),
    'scaleY': ({required on}) => MotionTransition(
      scaleY: on ? heldHalf : null,
      child: _child,
    ),
    'rotation': ({required on}) => MotionTransition(
      rotation: on ? heldHalf : null,
      child: _child,
    ),
    'alignment': ({required on}) => on
        ? MotionTransition(
            alignment: Alignment.topLeft,
            child: _child,
          )
        : MotionTransition(
            child: _child,
          ),
    'opacity': ({required on}) => MotionTransition(
      opacity: on ? heldHalf : null,
      child: _child,
    ),
    'blur': ({required on}) => MotionTransition(
      blur: on ? heldHalf : null,
      child: _child,
    ),
    'pose': ({required on}) => MotionTransition(
      pose: on ? heldPose : null,
      child: _child,
    ),
    'width': ({required on}) => MotionTransition(
      width: on ? heldHalf : null,
      child: _child,
    ),
    'height': ({required on}) => MotionTransition(
      height: on ? heldHalf : null,
      child: _child,
    ),
    'borderRadius': ({required on}) => MotionTransition(
      borderRadius: on ? BorderRadius.zero : null,
      child: _child,
    ),
    'hitPolicy': ({required on}) => MotionTransition(
      hitPolicy: on
          ? MotionHitPolicy.values.last
          : MotionHitPolicy.values.first,
      child: _child,
    ),
    'semanticsPolicy': ({required on}) => MotionTransition(
      semanticsPolicy: on
          ? MotionSemanticsPolicy.values.last
          : MotionSemanticsPolicy.values.first,
      child: _child,
    ),
  },
  'MotionValueBuilder, child': {
    'from': ({required on}) => MotionValueBuilder(
      value: 1.0,
      builder: (_, _, child) => child!,
      from: on ? 0.5 : null,
      child: _child,
    ),
    'animation': ({required on}) => on
        ? MotionValueBuilder(
            value: 1.0,
            builder: (_, _, child) => child!,
            animation: Spring.smooth,
            child: _child,
          )
        : MotionValueBuilder(
            value: 1.0,
            builder: (_, _, child) => child!,
            child: _child,
          ),
    'delay': ({required on}) => on
        ? MotionValueBuilder(
            value: 1.0,
            builder: (_, _, child) => child!,
            delay: 1,
            child: _child,
          )
        : MotionValueBuilder(
            value: 1.0,
            builder: (_, _, child) => child!,
            child: _child,
          ),
    'converter': ({required on}) => MotionValueBuilder(
      value: 1.0,
      builder: (_, _, child) => child!,
      converter: on ? MotionConverter.opacity : null,
      child: _child,
    ),
  },
  'MotionVisibility, child': {
    'maintainPaint': ({required on}) => MotionVisibility(
      visible: heldFlag,
      maintainPaint: on,
      child: _child,
    ),
    'maintainInteractivity': ({required on}) => MotionVisibility(
      visible: heldFlag,
      maintainInteractivity: on,
      child: _child,
    ),
    'maintainSemantics': ({required on}) => MotionVisibility(
      visible: heldFlag,
      maintainSemantics: on,
      child: _child,
    ),
  },
  'RawGlassAlert, child': {
    'anchorPoint': ({required on}) => RawGlassAlert(
      motion: AlertMotion(),
      child: _child,
      anchorPoint: on ? const Offset(300, 100) : null,
    ),
    'margin': ({required on}) => on
        ? RawGlassAlert(
            motion: AlertMotion(),
            child: _child,
            margin: const EdgeInsets.all(3),
          )
        : RawGlassAlert(
            motion: AlertMotion(),
            child: _child,
          ),
    'alignment': ({required on}) => on
        ? RawGlassAlert(
            motion: AlertMotion(),
            child: _child,
            alignment: Alignment.topLeft,
          )
        : RawGlassAlert(
            motion: AlertMotion(),
            child: _child,
          ),
    'pivot': ({required on}) => on
        ? RawGlassAlert(
            motion: AlertMotion(),
            child: _child,
            pivot: Alignment.topLeft,
          )
        : RawGlassAlert(
            motion: AlertMotion(),
            child: _child,
          ),
  },
  'RawGlassButton, child': {
    'autorepeat': ({required on}) => RawGlassButton(
      onPressed: () {},
      builder: (_, details) => details.label,
      child: _child,
      autorepeat: on,
    ),
    'shape': ({required on}) => on
        ? RawGlassButton(
            onPressed: () {},
            builder: (_, details) => details.label,
            child: _child,
            shape: const LiquidOval(),
          )
        : RawGlassButton(
            onPressed: () {},
            builder: (_, details) => details.label,
            child: _child,
          ),
    'statesController': ({required on}) => RawGlassButton(
      onPressed: () {},
      builder: (_, details) => details.label,
      child: _child,
      statesController: on ? heldStates : null,
    ),
    'role': ({required on}) => RawGlassButton(
      onPressed: () {},
      builder: (_, details) => details.label,
      child: _child,
      role: on ? GlassButtonRole.values.last : GlassButtonRole.values.first,
    ),
    'isSelected': ({required on}) => RawGlassButton(
      onPressed: () {},
      builder: (_, details) => details.label,
      child: _child,
      isSelected: on ? true : null,
    ),
    'focusNode': ({required on}) => RawGlassButton(
      onPressed: () {},
      builder: (_, details) => details.label,
      child: _child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => RawGlassButton(
      onPressed: () {},
      builder: (_, details) => details.label,
      child: _child,
      autofocus: on,
    ),
    'semanticLabel': ({required on}) => RawGlassButton(
      onPressed: () {},
      builder: (_, details) => details.label,
      child: _child,
      semanticLabel: on ? 'other' : null,
    ),
  },
  'RawGlassContextMenu, child': {
    'layout': ({required on}) => on
        ? RawGlassContextMenu(
            menuChildren: heldEntries,
            child: _child,
            rowBuilder: (_, _) => heldOther,
            backgroundBuilder: (_, _) => heldOther,
            layout: const GlassMenuRowsLayout(
              metrics: GlassMenuMetrics(width: 200),
            ),
          )
        : RawGlassContextMenu(
            menuChildren: heldEntries,
            child: _child,
            rowBuilder: (_, _) => heldOther,
            backgroundBuilder: (_, _) => heldOther,
          ),
    'motion': ({required on}) => RawGlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      motion: on ? const GlassMenuMotionStyle() : null,
    ),
    'textStyle': ({required on}) => RawGlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      textStyle: on ? const TextStyle(fontSize: 15) : null,
    ),
    'dimmingColor': ({required on}) => RawGlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      dimmingColor: on ? heldColor : null,
    ),
    'borderRadius': ({required on}) => on
        ? RawGlassContextMenu(
            menuChildren: heldEntries,
            child: _child,
            rowBuilder: (_, _) => heldOther,
            backgroundBuilder: (_, _) => heldOther,
            borderRadius: const BorderRadius.all(Radius.circular(8)),
          )
        : RawGlassContextMenu(
            menuChildren: heldEntries,
            child: _child,
            rowBuilder: (_, _) => heldOther,
            backgroundBuilder: (_, _) => heldOther,
          ),
    'previewBorderRadius': ({required on}) => on
        ? RawGlassContextMenu(
            menuChildren: heldEntries,
            child: _child,
            rowBuilder: (_, _) => heldOther,
            backgroundBuilder: (_, _) => heldOther,
            previewBorderRadius: BorderRadius.zero,
          )
        : RawGlassContextMenu(
            menuChildren: heldEntries,
            child: _child,
            rowBuilder: (_, _) => heldOther,
            backgroundBuilder: (_, _) => heldOther,
          ),
    'controller': ({required on}) => RawGlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      controller: on ? heldMenu : null,
    ),
    'onOpen': ({required on}) => RawGlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      onOpen: on ? () {} : null,
    ),
    'onClose': ({required on}) => RawGlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      onClose: on ? () {} : null,
    ),
    'enabled': ({required on}) => RawGlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      enabled: on,
    ),
    'semanticLabel': ({required on}) => RawGlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      semanticLabel: on ? 'other' : null,
    ),
    'menuOrder': ({required on}) => RawGlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      menuOrder: on ? GlassMenuOrder.values.last : GlassMenuOrder.values.first,
    ),
    'onPreviewPressed': ({required on}) => RawGlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      onPreviewPressed: on ? (_) {} : null,
    ),
    'statesController': ({required on}) => RawGlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => RawGlassContextMenu(
      menuChildren: heldEntries,
      child: _child,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      focusNode: on ? heldFocus : null,
    ),
  },
  'RawGlassMenuAnchor, child': {
    'layout': ({required on}) => on
        ? RawGlassMenuAnchor(
            menuChildren: heldEntries,
            rowBuilder: (_, _) => heldOther,
            backgroundBuilder: (_, _) => heldOther,
            layout: const GlassMenuRowsLayout(
              metrics: GlassMenuMetrics(width: 200),
            ),
            child: _child,
          )
        : RawGlassMenuAnchor(
            menuChildren: heldEntries,
            rowBuilder: (_, _) => heldOther,
            backgroundBuilder: (_, _) => heldOther,
            child: _child,
          ),
    'motion': ({required on}) => RawGlassMenuAnchor(
      menuChildren: heldEntries,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      motion: on ? const GlassMenuMotionStyle() : null,
      child: _child,
    ),
    'textStyle': ({required on}) => RawGlassMenuAnchor(
      menuChildren: heldEntries,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      textStyle: on ? const TextStyle(fontSize: 15) : null,
      child: _child,
    ),
    'sharesGlass': ({required on}) => RawGlassMenuAnchor(
      menuChildren: heldEntries,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      sharesGlass: on,
      child: _child,
    ),
    'controller': ({required on}) => RawGlassMenuAnchor(
      menuChildren: heldEntries,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      child: _child,
      controller: on ? heldMenu : null,
    ),
    'onOpen': ({required on}) => RawGlassMenuAnchor(
      menuChildren: heldEntries,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      child: _child,
      onOpen: on ? () {} : null,
    ),
    'onClose': ({required on}) => RawGlassMenuAnchor(
      menuChildren: heldEntries,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      child: _child,
      onClose: on ? () {} : null,
    ),
    'enabled': ({required on}) => RawGlassMenuAnchor(
      menuChildren: heldEntries,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      child: _child,
      enabled: on,
    ),
    'semanticLabel': ({required on}) => RawGlassMenuAnchor(
      menuChildren: heldEntries,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      child: _child,
      semanticLabel: on ? 'other' : null,
    ),
    'menuOrder': ({required on}) => RawGlassMenuAnchor(
      menuChildren: heldEntries,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      child: _child,
      menuOrder: on ? GlassMenuOrder.values.last : GlassMenuOrder.values.first,
    ),
    'sourceOf': ({required on}) => RawGlassMenuAnchor(
      menuChildren: heldEntries,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      child: _child,
      sourceOf: on ? (_) => null : null,
    ),
    'heldSource': ({required on}) => RawGlassMenuAnchor(
      menuChildren: heldEntries,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      child: _child,
      heldSource: on ? heldSource : null,
    ),
    'scalesOnTouch': ({required on}) => RawGlassMenuAnchor(
      menuChildren: heldEntries,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      child: _child,
      scalesOnTouch: on,
    ),
    'selection': ({required on}) => RawGlassMenuAnchor(
      menuChildren: heldEntries,
      rowBuilder: (_, _) => heldOther,
      backgroundBuilder: (_, _) => heldOther,
      child: _child,
      selection: on ? const GlassMenuSelection(value: 1) : null,
    ),
  },
  'RawGlassReorderHandle, child': {
    'semanticLabel': ({required on}) => RawGlassReorderHandle(
      child: _child,
      semanticLabel: on ? 'other' : null,
    ),
    'enabled': ({required on}) => RawGlassReorderHandle(
      child: _child,
      enabled: on,
    ),
    'statesController': ({required on}) => RawGlassReorderHandle(
      child: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => RawGlassReorderHandle(
      child: _child,
      focusNode: on ? heldFocus : null,
    ),
  },
  'RawGlassSectionIndex, child': {
    'onSelected': ({required on}) => RawGlassSectionIndex(
      titles: const ['A', 'B'],
      child: _child,
      onSelected: on ? (_) {} : null,
    ),
    'sectionForTitle': ({required on}) => RawGlassSectionIndex(
      titles: const ['A', 'B'],
      child: _child,
      sectionForTitle: on ? (index) => index : null,
    ),
    'metrics': ({required on}) => on
        ? RawGlassSectionIndex(
            titles: const ['A', 'B'],
            child: _child,
            metrics: GlassSectionIndexMetrics.insetGrouped,
          )
        : RawGlassSectionIndex(
            titles: const ['A', 'B'],
            child: _child,
          ),
    'inset': ({required on}) => RawGlassSectionIndex(
      titles: const ['A', 'B'],
      child: _child,
      inset: on ? 1 : null,
    ),
    'statesController': ({required on}) => RawGlassSectionIndex(
      titles: const ['A', 'B'],
      child: _child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => RawGlassSectionIndex(
      titles: const ['A', 'B'],
      child: _child,
      focusNode: on ? heldFocus : null,
    ),
    'semanticLabel': ({required on}) => RawGlassSectionIndex(
      titles: const ['A', 'B'],
      child: _child,
      semanticLabel: on ? 'other' : null,
    ),
  },
  'RawGlassSwipeActions, child': {
    'trailing': ({required on}) => on
        ? RawGlassSwipeActions(
            actionBuilder: (_, _) => heldOther,
            child: _child,
            trailing: heldActions,
          )
        : RawGlassSwipeActions(
            actionBuilder: (_, _) => heldOther,
            child: _child,
          ),
    'leading': ({required on}) => on
        ? RawGlassSwipeActions(
            actionBuilder: (_, _) => heldOther,
            child: _child,
            trailing: heldActions,
            leading: heldActions,
          )
        : RawGlassSwipeActions(
            actionBuilder: (_, _) => heldOther,
            child: _child,
            trailing: heldActions,
          ),
    'trailingFullSwipe': ({required on}) => RawGlassSwipeActions(
      actionBuilder: (_, _) => heldOther,
      child: _child,
      trailing: heldActions,
      trailingFullSwipe: on,
    ),
    'leadingFullSwipe': ({required on}) => RawGlassSwipeActions(
      actionBuilder: (_, _) => heldOther,
      child: _child,
      trailing: heldActions,
      leadingFullSwipe: on,
    ),
    'swipedColor': ({required on}) => RawGlassSwipeActions(
      actionBuilder: (_, _) => heldOther,
      child: _child,
      trailing: heldActions,
      swipedColor: on ? heldColor : null,
    ),
    'revealColor': ({required on}) => RawGlassSwipeActions(
      actionBuilder: (_, _) => heldOther,
      child: _child,
      trailing: heldActions,
      revealColor: on ? heldColor : null,
    ),
    'focusDecoration': ({required on}) => RawGlassSwipeActions(
      actionBuilder: (_, _) => heldOther,
      child: _child,
      trailing: heldActions,
      focusDecoration: on ? heldDecoration : null,
    ),
    'spring': ({required on}) => RawGlassSwipeActions(
      actionBuilder: (_, _) => heldOther,
      child: _child,
      trailing: heldActions,
      spring: on ? Spring.smooth : null,
    ),
    'actionSpring': ({required on}) => RawGlassSwipeActions(
      actionBuilder: (_, _) => heldOther,
      child: _child,
      trailing: heldActions,
      actionSpring: on ? Spring.smooth : null,
    ),
    'stagger': ({required on}) => on
        ? RawGlassSwipeActions(
            actionBuilder: (_, _) => heldOther,
            child: _child,
            trailing: heldActions,
            stagger: const Duration(milliseconds: 40),
          )
        : RawGlassSwipeActions(
            actionBuilder: (_, _) => heldOther,
            child: _child,
            trailing: heldActions,
          ),
    'controller': ({required on}) => RawGlassSwipeActions(
      actionBuilder: (_, _) => heldOther,
      child: _child,
      trailing: heldActions,
      controller: on ? heldSwipe : null,
    ),
    'statesController': ({required on}) => RawGlassSwipeActions(
      actionBuilder: (_, _) => heldOther,
      child: _child,
      trailing: heldActions,
      statesController: on ? heldStates : null,
    ),
  },
  'RawGlassTabBar, accessory': {
    'onReselected': ({required on}) => RawGlassTabBar(
      itemCount: 1,
      selectedIndex: 1,
      onChanged: (_) {},
      itemBuilder: (_, _) => heldOther,
      builder: (_, details) => details.items(),
      onReselected: on ? (_) {} : null,
      accessory: _child,
      accessoryBuilder: (_, details) => details.child,
    ),
    'disabledItems': ({required on}) => on
        ? RawGlassTabBar(
            itemCount: 1,
            selectedIndex: 1,
            onChanged: (_) {},
            itemBuilder: (_, _) => heldOther,
            builder: (_, details) => details.items(),
            disabledItems: const {0},
            accessory: _child,
            accessoryBuilder: (_, details) => details.child,
          )
        : RawGlassTabBar(
            itemCount: 1,
            selectedIndex: 1,
            onChanged: (_) {},
            itemBuilder: (_, _) => heldOther,
            builder: (_, details) => details.items(),
            accessory: _child,
            accessoryBuilder: (_, details) => details.child,
          ),
    'itemKeys': ({required on}) => RawGlassTabBar(
      itemCount: 1,
      selectedIndex: 1,
      onChanged: (_) {},
      itemBuilder: (_, _) => heldOther,
      builder: (_, details) => details.items(),
      itemKeys: on ? const ['a'] : null,
      accessory: _child,
      accessoryBuilder: (_, details) => details.child,
    ),
    'metrics': ({required on}) => on
        ? RawGlassTabBar(
            itemCount: 1,
            selectedIndex: 1,
            onChanged: (_) {},
            itemBuilder: (_, _) => heldOther,
            builder: (_, details) => details.items(),
            metrics: GlassTabBarMetrics.wide,
            accessory: _child,
            accessoryBuilder: (_, details) => details.child,
          )
        : RawGlassTabBar(
            itemCount: 1,
            selectedIndex: 1,
            onChanged: (_) {},
            itemBuilder: (_, _) => heldOther,
            builder: (_, details) => details.items(),
            accessory: _child,
            accessoryBuilder: (_, details) => details.child,
          ),
    'minimizeBehavior': ({required on}) => RawGlassTabBar(
      itemCount: 1,
      selectedIndex: 1,
      onChanged: (_) {},
      itemBuilder: (_, _) => heldOther,
      builder: (_, details) => details.items(),
      minimizeBehavior: on
          ? GlassTabBarMinimizeBehavior.values.last
          : GlassTabBarMinimizeBehavior.values.first,
      accessory: _child,
      accessoryBuilder: (_, details) => details.child,
    ),
    'scroll': ({required on}) => RawGlassTabBar(
      itemCount: 1,
      selectedIndex: 1,
      onChanged: (_) {},
      itemBuilder: (_, _) => heldOther,
      builder: (_, details) => details.items(),
      scroll: on ? ValueNotifier<MotionScroll?>(null) : null,
      accessory: _child,
      accessoryBuilder: (_, details) => details.child,
    ),
    'statusBarTaps': ({required on}) => RawGlassTabBar(
      itemCount: 1,
      selectedIndex: 1,
      onChanged: (_) {},
      itemBuilder: (_, _) => heldOther,
      builder: (_, details) => details.items(),
      statusBarTaps: on ? heldHalf : null,
      accessory: _child,
      accessoryBuilder: (_, details) => details.child,
    ),
    'statesController': ({required on}) => RawGlassTabBar(
      itemCount: 1,
      selectedIndex: 1,
      onChanged: (_) {},
      itemBuilder: (_, _) => heldOther,
      builder: (_, details) => details.items(),
      accessory: _child,
      accessoryBuilder: (_, details) => details.child,
      statesController: on ? heldStates : null,
    ),
    'focusNode': ({required on}) => RawGlassTabBar(
      itemCount: 1,
      selectedIndex: 1,
      onChanged: (_) {},
      itemBuilder: (_, _) => heldOther,
      builder: (_, details) => details.items(),
      accessory: _child,
      accessoryBuilder: (_, details) => details.child,
      focusNode: on ? heldFocus : null,
    ),
    'autofocus': ({required on}) => RawGlassTabBar(
      itemCount: 1,
      selectedIndex: 1,
      onChanged: (_) {},
      itemBuilder: (_, _) => heldOther,
      builder: (_, details) => details.items(),
      accessory: _child,
      accessoryBuilder: (_, details) => details.child,
      autofocus: on,
    ),
    'semanticLabel': ({required on}) => RawGlassTabBar(
      itemCount: 1,
      selectedIndex: 1,
      onChanged: (_) {},
      itemBuilder: (_, _) => heldOther,
      builder: (_, details) => details.items(),
      accessory: _child,
      accessoryBuilder: (_, details) => details.child,
      semanticLabel: on ? 'other' : null,
    ),
    'itemLabels': ({required on}) => RawGlassTabBar(
      itemCount: 1,
      selectedIndex: 1,
      onChanged: (_) {},
      itemBuilder: (_, _) => heldOther,
      builder: (_, details) => details.items(),
      accessory: _child,
      accessoryBuilder: (_, details) => details.child,
      itemLabels: on ? const ['a'] : null,
    ),
    'itemValues': ({required on}) => RawGlassTabBar(
      itemCount: 1,
      selectedIndex: 1,
      onChanged: (_) {},
      itemBuilder: (_, _) => heldOther,
      builder: (_, details) => details.items(),
      accessory: _child,
      accessoryBuilder: (_, details) => details.child,
      itemValues: on ? const ['a'] : null,
    ),
    'largeContentBuilder': ({required on}) => RawGlassTabBar(
      itemCount: 1,
      selectedIndex: 1,
      onChanged: (_) {},
      itemBuilder: (_, _) => heldOther,
      builder: (_, details) => details.items(),
      accessory: _child,
      accessoryBuilder: (_, details) => details.child,
      largeContentBuilder: on ? (_, _) => heldOther : null,
    ),
  },
  'RawGlassToaster, child': {
    'alignment': ({required on}) => on
        ? RawGlassToaster(
            child: _child,
            alignment: Alignment.topLeft,
          )
        : RawGlassToaster(
            child: _child,
          ),
    'maxShown': ({required on}) => on
        ? RawGlassToaster(
            child: _child,
            maxShown: 1,
          )
        : RawGlassToaster(
            child: _child,
          ),
    'margin': ({required on}) => on
        ? RawGlassToaster(
            child: _child,
            margin: 1,
          )
        : RawGlassToaster(
            child: _child,
          ),
    'gap': ({required on}) => on
        ? RawGlassToaster(
            child: _child,
            gap: 1,
          )
        : RawGlassToaster(
            child: _child,
          ),
    'maxWidth': ({required on}) => on
        ? RawGlassToaster(
            child: _child,
            maxWidth: 1,
          )
        : RawGlassToaster(
            child: _child,
          ),
    'minHeight': ({required on}) => on
        ? RawGlassToaster(
            child: _child,
            minHeight: 1,
          )
        : RawGlassToaster(
            child: _child,
          ),
    'dismissDirection': ({required on}) => RawGlassToaster(
      child: _child,
      dismissDirection: on
          ? AxisDirection.values.last
          : AxisDirection.values.first,
    ),
    'planner': ({required on}) => on
        ? RawGlassToaster(
            child: _child,
            planner: const LayoutPlanner.flip(),
          )
        : RawGlassToaster(
            child: _child,
          ),
  },
  'RawGlassTooltip, child': {
    'message': ({required on}) => RawGlassTooltip(
      builder: (_, _) => heldOther,
      child: _child,
      message: on ? 'other' : null,
      configurationAt: (_) => null,
    ),
    'enabled': ({required on}) => RawGlassTooltip(
      builder: (_, _) => heldOther,
      child: _child,
      message: 'hint',
      enabled: on,
      configurationAt: (_) => null,
    ),
    'waitDuration': ({required on}) => on
        ? RawGlassTooltip(
            builder: (_, _) => heldOther,
            child: _child,
            message: 'hint',
            waitDuration: const Duration(milliseconds: 40),
            configurationAt: (_) => null,
          )
        : RawGlassTooltip(
            builder: (_, _) => heldOther,
            child: _child,
            message: 'hint',
            configurationAt: (_) => null,
          ),
    'gap': ({required on}) => on
        ? RawGlassTooltip(
            builder: (_, _) => heldOther,
            child: _child,
            message: 'hint',
            gap: 1,
            configurationAt: (_) => null,
          )
        : RawGlassTooltip(
            builder: (_, _) => heldOther,
            child: _child,
            message: 'hint',
            configurationAt: (_) => null,
          ),
    'margin': ({required on}) => on
        ? RawGlassTooltip(
            builder: (_, _) => heldOther,
            child: _child,
            message: 'hint',
            margin: 1,
            configurationAt: (_) => null,
          )
        : RawGlassTooltip(
            builder: (_, _) => heldOther,
            child: _child,
            message: 'hint',
            configurationAt: (_) => null,
          ),
    'maxWidth': ({required on}) => on
        ? RawGlassTooltip(
            builder: (_, _) => heldOther,
            child: _child,
            message: 'hint',
            maxWidth: 1,
            configurationAt: (_) => null,
          )
        : RawGlassTooltip(
            builder: (_, _) => heldOther,
            child: _child,
            message: 'hint',
            configurationAt: (_) => null,
          ),
    'configurationAt': ({required on}) => RawGlassTooltip(
      builder: (_, _) => heldOther,
      child: _child,
      message: 'hint',
      configurationAt: on
          ? (_) => const GlassTooltipConfiguration('other')
          : null,
    ),
  },
};
