import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:sxwnl_spa_dart/sxwnl_spa_dart.dart';
import 'package:window_manager/window_manager.dart';

import 'core/app_controller.dart';
import 'core/i18n/app_localizations.dart';
import 'screens/calendar_page.dart';
import 'screens/earth_page.dart';
import 'screens/orbit_page.dart';
import 'screens/settings_page.dart';
import 'screens/today_page.dart';
import 'ui/app_theme.dart';
import 'ui/global_time_bar.dart';

bool get _isDesktopPlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux);

bool get _isMobilePlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (_isMobilePlatform) {
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
    ]);
  }

  if (_isDesktopPlatform) {
    await windowManager.ensureInitialized();
    const windowOptions = WindowOptions(
      minimumSize: Size(720, 560),
      titleBarStyle: TitleBarStyle.hidden,
      windowButtonVisibility: false,
    );
    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  runApp(const RiyuediApp());
}

class RiyuediApp extends StatefulWidget {
  const RiyuediApp({super.key, this.initialDate, this.initialRealtime});

  final AstroDateTime? initialDate;
  final AstroDateTime? initialRealtime;

  @override
  State<RiyuediApp> createState() => _RiyuediAppState();
}

class _RiyuediAppState extends State<RiyuediApp> {
  late final AppController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AppController(
      initialDate: widget.initialDate,
      initialRealtime: widget.initialRealtime,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _controller.darkModeNotifier,
        _controller.themePresetNotifier,
        _controller.languageNotifier,
      ]),
      builder: (context, child) => MaterialApp(
        onGenerateTitle: (context) => context.l10n.app_title,
        debugShowCheckedModeBanner: false,
        locale: _controller.language.locale,
        supportedLocales: GeneratedAppLocalizations.supportedLocales,
        localizationsDelegates: const [
          GeneratedAppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: buildTheme(dark: false, preset: _controller.themePreset),
        darkTheme: buildTheme(dark: true, preset: _controller.themePreset),
        themeMode: _controller.darkMode ? ThemeMode.dark : ThemeMode.light,
        scrollBehavior: const _NoElasticScrollBehavior(),
        builder: (context, child) =>
            _isDesktopPlatform ? VirtualWindowFrame(child: child!) : child!,
        home: child,
      ),
      child: CalendarShell(controller: _controller),
    );
  }
}

class _NoElasticScrollBehavior extends MaterialScrollBehavior {
  const _NoElasticScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const ClampingScrollPhysics();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

class ActiveTabScope extends InheritedWidget {
  const ActiveTabScope({
    super.key,
    required this.isActive,
    required super.child,
  });

  final bool isActive;

  static bool of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<ActiveTabScope>()
            ?.isActive ??
        true;
  }

  @override
  bool updateShouldNotify(ActiveTabScope oldWidget) =>
      isActive != oldWidget.isActive;
}

class _ActiveTabScope extends StatefulWidget {
  const _ActiveTabScope({
    required this.isActive,
    required this.controller,
    required this.builder,
  });

  final bool isActive;
  final AppController controller;
  final WidgetBuilder builder;

  @override
  State<_ActiveTabScope> createState() => _ActiveTabScopeState();
}

class _ActiveTabScopeState extends State<_ActiveTabScope> {
  Widget? _cachedChild;

  @override
  Widget build(BuildContext context) {
    if (widget.isActive) {
      return ActiveTabScope(
        isActive: true,
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            _cachedChild = widget.builder(context);
            return _cachedChild!;
          },
        ),
      );
    } else {
      _cachedChild ??= widget.builder(context);
      return ActiveTabScope(isActive: false, child: _cachedChild!);
    }
  }
}

class CalendarShell extends StatefulWidget {
  const CalendarShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<CalendarShell> createState() => _CalendarShellState();
}

class _CalendarShellState extends State<CalendarShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    if (_isMobilePlatform) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(widget.controller.locate());
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final navLabels = [
      context.l10n.nav_today,
      context.l10n.nav_orbit,
      context.l10n.nav_calendar,
      context.l10n.nav_earth,
      context.l10n.nav_settings,
    ];
    final navDestinations = <Widget>[
      NavigationDestination(
        icon: const Icon(Icons.today_outlined),
        selectedIcon: const Icon(Icons.today_rounded),
        label: context.l10n.nav_today,
      ),
      NavigationDestination(
        icon: const Icon(Icons.stacked_line_chart_outlined),
        selectedIcon: const Icon(Icons.stacked_line_chart_rounded),
        label: context.l10n.nav_orbit,
      ),
      NavigationDestination(
        icon: const Icon(Icons.calendar_month_outlined),
        selectedIcon: const Icon(Icons.calendar_month_rounded),
        label: context.l10n.nav_calendar,
      ),
      NavigationDestination(
        icon: const Icon(Icons.public_outlined),
        selectedIcon: const Icon(Icons.public_rounded),
        label: context.l10n.nav_earth,
      ),
      NavigationDestination(
        icon: const Icon(Icons.tune_outlined),
        selectedIcon: const Icon(Icons.tune_rounded),
        label: context.l10n.nav_settings,
      ),
    ];

    final navRailDestinations = <NavigationRailDestination>[
      NavigationRailDestination(
        icon: const Icon(Icons.today_outlined),
        selectedIcon: const Icon(Icons.today_rounded),
        label: Text(context.l10n.nav_today),
      ),
      NavigationRailDestination(
        icon: const Icon(Icons.stacked_line_chart_outlined),
        selectedIcon: const Icon(Icons.stacked_line_chart_rounded),
        label: Text(context.l10n.nav_orbit),
      ),
      NavigationRailDestination(
        icon: const Icon(Icons.calendar_month_outlined),
        selectedIcon: const Icon(Icons.calendar_month_rounded),
        label: Text(context.l10n.nav_calendar),
      ),
      NavigationRailDestination(
        icon: const Icon(Icons.public_outlined),
        selectedIcon: const Icon(Icons.public_rounded),
        label: Text(context.l10n.nav_earth),
      ),
      NavigationRailDestination(
        icon: const Icon(Icons.tune_outlined),
        selectedIcon: const Icon(Icons.tune_rounded),
        label: Text(context.l10n.nav_settings),
      ),
    ];

    final pages = [
      _ActiveTabScope(
        isActive: _index == 0,
        controller: widget.controller,
        builder: (context) => TodayPage(controller: widget.controller),
      ),
      _ActiveTabScope(
        isActive: _index == 1,
        controller: widget.controller,
        builder: (context) => OrbitPage(controller: widget.controller),
      ),
      _ActiveTabScope(
        isActive: _index == 2,
        controller: widget.controller,
        builder: (context) => CalendarPage(controller: widget.controller),
      ),
      _ActiveTabScope(
        isActive: _index == 3,
        controller: widget.controller,
        builder: (context) => EarthPage(controller: widget.controller),
      ),
      _ActiveTabScope(
        isActive: _index == 4,
        controller: widget.controller,
        builder: (context) => SettingsPage(controller: widget.controller),
      ),
    ];

    final shell = LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 760;
        final content = SafeArea(
          child: Column(
            children: [
              GlobalTimeBar(controller: widget.controller),
              Expanded(
                child: IndexedStack(index: _index, children: pages),
              ),
            ],
          ),
        );
        if (!desktop) {
          return Scaffold(
            body: content,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (value) => setState(() => _index = value),
              destinations: navDestinations,
            ),
          );
        }
        return Scaffold(
          body: Row(
            children: [
              NavigationRail(
                minWidth: 62,
                selectedIndex: _index,
                labelType: NavigationRailLabelType.all,
                onDestinationSelected: (value) =>
                    setState(() => _index = value),
                destinations: navRailDestinations,
              ),
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: Theme.of(
                  context,
                ).colorScheme.outline.withValues(alpha: 0.3),
              ),
              Expanded(child: content),
            ],
          ),
        );
      },
    );

    if (!_isDesktopPlatform) return shell;

    return Column(
      children: [
        _DesktopTitleBar(pageTitle: navLabels[_index]),
        Expanded(child: shell),
      ],
    );
  }
}

class _DesktopTitleBar extends StatefulWidget {
  const _DesktopTitleBar({required this.pageTitle});

  final String pageTitle;

  @override
  State<_DesktopTitleBar> createState() => _DesktopTitleBarState();
}

class _DesktopTitleBarState extends State<_DesktopTitleBar>
    with WindowListener {
  bool _isMaximized = false;
  bool _isFocused = true;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() => setState(() => _isMaximized = true);

  @override
  void onWindowUnmaximize() => setState(() => _isMaximized = false);

  @override
  void onWindowFocus() => setState(() => _isFocused = true);

  @override
  void onWindowBlur() => setState(() => _isFocused = false);

  Future<void> _toggleMaximize() async {
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isChinese = Localizations.localeOf(context).languageCode == 'zh';
    final foreground = colors.onSurface.withValues(
      alpha: _isFocused ? 0.9 : 0.55,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        border: Border(
          bottom: BorderSide(color: colors.outline.withValues(alpha: 0.28)),
        ),
      ),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            Expanded(
              child: DragToMoveArea(
                child: Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: Row(
                    children: [
                      const _BrandMark(size: 28),
                      const SizedBox(width: 10),
                      Text(
                        context.l10n.app_title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 15,
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        color: colors.outline.withValues(alpha: 0.5),
                      ),
                      Flexible(
                        child: Text(
                          widget.pageTitle,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: foreground.withValues(alpha: 0.72),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _WindowControlButton(
              tooltip: isChinese ? '最小化' : 'Minimize',
              icon: Icons.remove_rounded,
              onPressed: windowManager.minimize,
            ),
            _WindowControlButton(
              tooltip: _isMaximized
                  ? (isChinese ? '向下还原' : 'Restore')
                  : (isChinese ? '最大化' : 'Maximize'),
              icon: _isMaximized
                  ? Icons.filter_none_rounded
                  : Icons.crop_square_rounded,
              iconSize: _isMaximized ? 15 : 16,
              onPressed: _toggleMaximize,
            ),
            _WindowControlButton(
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              icon: Icons.close_rounded,
              isClose: true,
              onPressed: windowManager.close,
            ),
          ],
        ),
      ),
    );
  }
}

class _WindowControlButton extends StatelessWidget {
  const _WindowControlButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.iconSize = 18,
    this.isClose = false,
  });

  final String tooltip;
  final IconData icon;
  final Future<void> Function() onPressed;
  final double iconSize;
  final bool isClose;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hoverColor = isClose
        ? const Color(0xFFC42B1C)
        : colors.primary.withValues(alpha: 0.13);

    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 46,
        height: 48,
        child: IconButton(
          onPressed: onPressed,
          icon: Icon(icon, size: iconSize),
          color: colors.onSurface.withValues(alpha: 0.78),
          hoverColor: hoverColor,
          highlightColor: hoverColor.withValues(alpha: 0.8),
          style: IconButton.styleFrom(shape: const RoundedRectangleBorder())
              .copyWith(
                foregroundColor: WidgetStateProperty.resolveWith(
                  (states) => isClose && states.contains(WidgetState.hovered)
                      ? Colors.white
                      : colors.onSurface.withValues(alpha: 0.78),
                ),
              ),
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({this.size = 42});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.14),
        shape: BoxShape.circle,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.circle, size: size * 0.45, color: colors.primary),
          Transform.translate(
            offset: Offset(size * 0.19, -size * 0.19),
            child: Icon(
              Icons.circle,
              size: size * 0.19,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
