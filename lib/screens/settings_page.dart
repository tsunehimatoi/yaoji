import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_controller.dart';
import '../core/geography_models.dart';
import '../core/geography_repository.dart';
import '../core/i18n/app_language.dart';
import '../core/i18n/app_localizations.dart';
import '../core/location_service.dart';
import '../ui/app_theme.dart';
import '../ui/common_widgets.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.controller,
    this.geographyRepository,
  });

  final AppController controller;
  final GeographyRepository? geographyRepository;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;

    final languageSection = _Section(
      title: context.l10n.language,
      child: ListTile(
        leading: const Icon(Icons.g_translate_rounded),
        title: Text(controller.language.displayName),
        subtitle: Text(context.l10n.select_language),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _showLanguageDialog(context),
      ),
    );

    final locationSection = _Section(
      title: context.l10n.observer_location,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _LocationSummary(
            controller: controller,
            coordinate: _coordinate,
            onLocate: () => _locate(context),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.public_rounded),
            title: Text(context.l10n.select_city),
            subtitle: Text(context.l10n.geographic_place_hint),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _showGeographicPlace(context),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.add_location_alt_outlined),
            title: Text(context.l10n.custom_coordinates),
            subtitle: Text(
              '${controller.place.name} · ${controller.place.latitude}, ${controller.place.longitude}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showManualPlace(context),
          ),
        ],
      ),
    );

    final timezoneSection = _Section(
      title: context.l10n.timezone_title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.schedule_rounded),
            value: controller.automaticTimezone,
            onChanged: controller.setAutomaticTimezone,
            title: Text(context.l10n.timezone_auto_title),
            subtitle: Text(context.l10n.timezone_auto_hint),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.public_rounded),
            title: Text(
              'UTC${_timezone(controller.place.timezone)}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            subtitle: Text(
              controller.automaticTimezone
                  ? controller.timezoneName ?? context.l10n.timezone_resolving
                  : context.l10n.timezone_manual_hint,
            ),
            trailing: controller.automaticTimezone
                ? const Icon(Icons.lock_outline_rounded)
                : const Icon(Icons.edit_outlined),
            onTap: controller.automaticTimezone
                ? null
                : () => _showTimezone(context),
          ),
        ],
      ),
    );

    final displaySection = _Section(
      title: context.l10n.theme_mode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.dark_mode_outlined),
            value: controller.darkMode,
            onChanged: controller.setDarkMode,
            title: Text(context.l10n.theme_dark),
            subtitle: Text(context.l10n.theme_mode),
          ),
          const Divider(height: 1),
          _ThemePresetSelector(controller: controller),
        ],
      ),
    );

    final calendarDisplaySection = _Section(
      title: context.l10n.calendar_display,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.celebration_outlined),
            value: controller.showFestivals,
            onChanged: controller.setShowFestivals,
            title: Text(context.l10n.festival),
          ),
          const Divider(height: 1),
          SwitchListTile(
            secondary: const Icon(Icons.eco_outlined),
            value: controller.showSolarTerms,
            onChanged: controller.setShowSolarTerms,
            title: Text(context.l10n.solar_terms),
          ),
          const Divider(height: 1),
          SwitchListTile(
            secondary: const Icon(Icons.timelapse_rounded),
            value: controller.showCycles,
            onChanged: controller.setShowCycles,
            title: Text(context.l10n.cycle_label),
          ),
        ],
      ),
    );

    final precisionSection = _Section(
      title: context.l10n.precision_sources,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: const Icon(Icons.functions_rounded),
            title: Text(context.l10n.precision_algorithm_title),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.l10n.precision_algorithm_short),
                  const SizedBox(height: 3),
                  Text(
                    context.l10n.precision_algorithm_detail,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final aboutSection = _Section(
      title: context.l10n.about,
      child: ListTile(
        leading: const Icon(Icons.blur_circular_outlined),
        title: Text(context.l10n.app_title),
        subtitle: Text(context.l10n.description),
      ),
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 28 : 12, 14, wide ? 28 : 12, 24),
      children: [
        PageHeader(
          eyebrow: context.l10n.app_title,
          title: context.l10n.settings_title,
        ),
        const SizedBox(height: 14),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    languageSection,
                    const SizedBox(height: 18),
                    locationSection,
                    const SizedBox(height: 18),
                    timezoneSection,
                    const SizedBox(height: 18),
                    aboutSection,
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  children: [
                    displaySection,
                    const SizedBox(height: 18),
                    calendarDisplaySection,
                    const SizedBox(height: 18),
                    precisionSection,
                  ],
                ),
              ),
            ],
          )
        else ...[
          languageSection,
          const SizedBox(height: 18),
          locationSection,
          const SizedBox(height: 18),
          timezoneSection,
          const SizedBox(height: 18),
          displaySection,
          const SizedBox(height: 18),
          calendarDisplaySection,
          const SizedBox(height: 18),
          precisionSection,
          const SizedBox(height: 18),
          aboutSection,
        ],
      ],
    );
  }

  Future<void> _showLanguageDialog(BuildContext context) async {
    final selected = await showDialog<AppLanguage>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.select_language),
        content: SizedBox(
          width: 320,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: AppLanguage.values.map((lang) {
                final isSelected = controller.language == lang;
                return ListTile(
                  title: Text(
                    lang == AppLanguage.system
                        ? context.l10n.language_system
                        : lang.displayName,
                    style: TextStyle(
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                  ),
                  trailing: isSelected
                      ? Icon(
                          Icons.check_rounded,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : null,
                  onTap: () => Navigator.pop(context, lang),
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel),
          ),
        ],
      ),
    );
    if (selected != null) {
      controller.setLanguage(selected);
    }
  }

  String _coordinate(double value, String positive, String negative) =>
      '${value.abs().toStringAsFixed(2)}°${value >= 0 ? positive : negative}';

  String _timezone(double value) =>
      '${value >= 0 ? '+' : ''}${value.toStringAsFixed(value % 1 == 0 ? 0 : 1)}';

  Future<void> _locate(BuildContext context) async {
    await controller.locate();
    if (!context.mounted ||
        controller.locationMessage == null ||
        controller.locationState == LocationRequestState.located) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.localizeNotice(controller.locationMessage!),
          ),
          action:
              controller.locationState ==
                      LocationRequestState.serviceDisabled ||
                  controller.locationState == LocationRequestState.deniedForever
              ? SnackBarAction(
                  label: context.l10n.system_settings,
                  onPressed: controller.openSystemSettings,
                )
              : null,
        ),
      );
  }

  Future<void> _showManualPlace(BuildContext context) async {
    final name = TextEditingController(text: controller.place.name);
    final longitude = TextEditingController(
      text: '${controller.place.longitude}',
    );
    final latitude = TextEditingController(
      text: '${controller.place.latitude}',
    );
    String? error;
    bool isReverseGeocoding = false;

    final value = await showDialog<_CoordinateSelection>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(context.l10n.manual_place_title),
          content: SizedBox(
            width: 430,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: name,
                  decoration: InputDecoration(
                    labelText: context.l10n.place_name_label,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _NumberField(
                        controller: longitude,
                        label: context.l10n.longitude_label,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _NumberField(
                        controller: latitude,
                        label: context.l10n.latitude_label,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: isReverseGeocoding
                        ? null
                        : () async {
                            final lon = double.tryParse(longitude.text);
                            final lat = double.tryParse(latitude.text);
                            if (lon == null ||
                                lat == null ||
                                lon < -180 ||
                                lon > 180 ||
                                lat < -90 ||
                                lat > 90) {
                              setState(
                                () => error = context.l10n.error_invalid_coords,
                              );
                              return;
                            }
                            setState(() {
                              isReverseGeocoding = true;
                              error = null;
                            });
                            final result = await controller
                                .reverseGeocodeCoordinates(lat, lon);
                            setState(() {
                              isReverseGeocoding = false;
                              if (result != null) {
                                name.text = result;
                              } else {
                                error = context.l10n.error_city_not_found;
                              }
                            });
                          },
                    icon: isReverseGeocoding
                        ? const SizedBox.square(
                            dimension: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.travel_explore_rounded, size: 16),
                    label: Text(context.l10n.reverse_geocode_button),
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.cancel),
            ),
            FilledButton(
              onPressed: () {
                final lon = double.tryParse(longitude.text);
                final lat = double.tryParse(latitude.text);
                if (name.text.trim().isEmpty ||
                    lon == null ||
                    lat == null ||
                    lon < -180 ||
                    lon > 180 ||
                    lat < -90 ||
                    lat > 90) {
                  setState(() => error = context.l10n.error_check_name_coords);
                  return;
                }
                Navigator.pop(
                  context,
                  _CoordinateSelection(
                    name: name.text.trim(),
                    longitude: lon,
                    latitude: lat,
                  ),
                );
              },
              child: Text(context.l10n.save_button),
            ),
          ],
        ),
      ),
    );
    if (value != null) {
      controller.setCoordinates(
        name: value.name,
        longitude: value.longitude,
        latitude: value.latitude,
      );
    }
  }

  Future<void> _showGeographicPlace(BuildContext context) async {
    final value = await showDialog<_CoordinateSelection>(
      context: context,
      builder: (context) => _GeographyDialog(
        repository: geographyRepository ?? GeographyRepository.shared,
      ),
    );
    if (value == null) return;
    controller.setCoordinates(
      name: value.name,
      longitude: value.longitude,
      latitude: value.latitude,
      geonameId: value.geonameId,
    );
  }

  Future<void> _showTimezone(BuildContext context) async {
    final input = TextEditingController(text: '${controller.place.timezone}');
    String? error;
    final value = await showDialog<double>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(context.l10n.timezone_dialog_title),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _NumberField(
                  controller: input,
                  label: context.l10n.timezone_input_label,
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.cancel),
            ),
            FilledButton(
              onPressed: () {
                final timezone = double.tryParse(input.text);
                if (timezone == null || timezone < -12 || timezone > 14) {
                  setState(() => error = context.l10n.error_timezone_range);
                  return;
                }
                Navigator.pop(context, timezone);
              },
              child: Text(context.l10n.save_button),
            ),
          ],
        ),
      ),
    );
    if (value != null) controller.setTimezone(value);
  }
}

class _CoordinateSelection {
  const _CoordinateSelection({
    required this.name,
    required this.longitude,
    required this.latitude,
    this.geonameId,
  });

  final String name;
  final double longitude;
  final double latitude;
  final int? geonameId;
}

class _GeographyDialog extends StatefulWidget {
  const _GeographyDialog({required this.repository});

  final GeographyRepository repository;

  @override
  State<_GeographyDialog> createState() => _GeographyDialogState();
}

class _GeographyDialogState extends State<_GeographyDialog> {
  final TextEditingController _searchController = TextEditingController();
  GeographyRepository get _repository => widget.repository;
  final List<GeoPlace> _path = [];
  List<GeoPlace> _items = const [];
  List<GeoSearchResult> _searchResults = const [];
  GeoPlace? _selected;
  Locale? _locale;
  Timer? _searchTimer;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_scheduleSearch);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context);
    if (_locale != locale) {
      _locale = locale;
      _path.clear();
      _selected = null;
      _loadRoots();
    }
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRoots() async {
    await _load(() => _repository.roots(_locale!));
  }

  Future<void> _loadChildren(GeoPlace place) async {
    final existing = _path.indexWhere(
      (candidate) => candidate.geonameId == place.geonameId,
    );
    setState(() {
      _selected = place;
      if (existing >= 0) {
        _path.removeRange(existing + 1, _path.length);
      } else {
        _path.add(place);
      }
      _searchController.clear();
    });
    if (place.hasChildren) {
      await _load(() => _repository.children(place.geonameId, _locale!));
    } else if (mounted) {
      setState(() => _items = const []);
    }
  }

  Future<void> _load(Future<List<GeoPlace>> Function() action) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final value = await action();
      if (!mounted) return;
      setState(() {
        _items = value;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = context.l10n.geo_data_failed;
        _loading = false;
      });
    }
  }

  void _scheduleSearch() {
    _searchTimer?.cancel();
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      setState(() => _searchResults = const []);
      return;
    }
    _searchTimer = Timer(const Duration(milliseconds: 250), () async {
      try {
        final results = await _repository.search(query, _locale!);
        if (mounted && query == _searchController.text.trim()) {
          setState(() => _searchResults = results);
        }
      } catch (_) {
        if (mounted) setState(() => _searchResults = const []);
      }
    });
  }

  Future<void> _goToRoot() async {
    setState(() {
      _path.clear();
      _selected = null;
      _searchController.clear();
    });
    await _loadRoots();
  }

  Future<void> _goToDepth(int index) async {
    final place = _path[index];
    setState(() {
      _path.removeRange(index + 1, _path.length);
      _selected = place;
      _searchController.clear();
    });
    await _load(() => _repository.children(place.geonameId, _locale!));
  }

  Future<void> _openSearchResult(GeoSearchResult result) async {
    setState(() {
      _path
        ..clear()
        ..addAll(result.path.places);
      _selected = result.place;
      _searchController.clear();
    });
    if (result.place.hasChildren) {
      await _load(() => _repository.children(result.place.geonameId, _locale!));
    } else {
      setState(() => _items = const []);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.select_geo_title),
      content: SizedBox(
        width: 560,
        height: 500,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: context.l10n.search_place,
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _searchController.clear(),
                      )
                    : null,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _buildBreadcrumbs(),
            const SizedBox(height: 8),
            const Divider(height: 1),
            Expanded(child: _buildListContent()),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: _selected == null ? null : _submit,
          child: Text(context.l10n.set_as_observer),
        ),
      ],
    );
  }

  Widget _buildBreadcrumbs() {
    final chips = <Widget>[
      ActionChip(
        avatar: const Icon(Icons.public_rounded, size: 17),
        label: Text(context.l10n.step_select_country),
        onPressed: _goToRoot,
      ),
    ];
    for (var index = 0; index < _path.length; index++) {
      chips.add(
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 2),
          child: Icon(Icons.chevron_right, size: 18),
        ),
      );
      chips.add(
        ActionChip(
          label: Text(_path[index].name),
          onPressed: () => _goToDepth(index),
        ),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: chips),
    );
  }

  Widget _buildListContent() {
    if (_error != null) return Center(child: Text(_error!));
    if (_loading) return const Center(child: CircularProgressIndicator());
    final searching = _searchController.text.trim().isNotEmpty;
    if (searching) {
      if (_searchResults.isEmpty) {
        return Center(child: Text(context.l10n.no_matching_city));
      }
      return ListView.builder(
        itemCount: _searchResults.length,
        itemBuilder: (context, index) {
          final result = _searchResults[index];
          return ListTile(
            dense: true,
            selected: _selected?.geonameId == result.place.geonameId,
            leading: _levelIcon(result.place.level),
            title: Text(result.place.name),
            subtitle: Text(result.path.displayName()),
            trailing: result.place.hasChildren
                ? const Icon(Icons.chevron_right, size: 18)
                : null,
            onTap: () => _openSearchResult(result),
          );
        },
      );
    }
    if (_items.isEmpty) {
      return Center(child: Text(context.l10n.no_matching_city));
    }
    return ListView.builder(
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final place = _items[index];
        final selected = _selected?.geonameId == place.geonameId;
        return ListTile(
          dense: true,
          selected: selected,
          leading: _levelIcon(place.level),
          title: Text(place.name),
          subtitle: Text(
            '${place.level.name.toUpperCase()} · '
            '${place.latitude.toStringAsFixed(4)}, '
            '${place.longitude.toStringAsFixed(4)}',
          ),
          trailing: place.hasChildren
              ? const Icon(Icons.chevron_right, size: 18)
              : selected
              ? Icon(
                  Icons.check_circle,
                  color: Theme.of(context).colorScheme.primary,
                  size: 20,
                )
              : null,
          onTap: () => _loadChildren(place),
        );
      },
    );
  }

  void _submit() {
    final selection = _currentSelection;
    if (selection == null) return;
    Navigator.pop(context, selection);
  }

  _CoordinateSelection? get _currentSelection {
    final place = _selected;
    if (place == null) return null;
    final displayPath = _path.isEmpty ? [place] : _path;
    return _CoordinateSelection(
      name: displayPath.reversed.map((item) => item.name).join('，'),
      longitude: place.longitude,
      latitude: place.latitude,
      geonameId: place.effectiveGeonameId,
    );
  }

  Widget _levelIcon(GeoLevel level) {
    return Tooltip(
      message: level.name.toUpperCase(),
      child: Icon(switch (level) {
        GeoLevel.country => Icons.public_rounded,
        GeoLevel.admin1 => Icons.map_outlined,
        GeoLevel.admin2 => Icons.account_tree_outlined,
        GeoLevel.admin3 => Icons.schema_outlined,
        GeoLevel.locality => Icons.location_city_rounded,
      }, size: 20),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d*')),
      ],
      decoration: InputDecoration(labelText: label),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 18, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            const SizedBox(height: 6),
            child,
          ],
        ),
      ),
    );
  }
}

class _LocationSummary extends StatelessWidget {
  const _LocationSummary({
    required this.controller,
    required this.coordinate,
    required this.onLocate,
  });

  final AppController controller;
  final String Function(double, String, String) coordinate;
  final VoidCallback onLocate;

  @override
  Widget build(BuildContext context) {
    final checking = controller.locationState == LocationRequestState.checking;
    final button = FilledButton.tonalIcon(
      onPressed: controller.canAutoLocate && !checking ? onLocate : null,
      icon: checking
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.my_location_rounded),
      label: Text(
        controller.canAutoLocate
            ? context.l10n.locate_gps
            : context.l10n.not_supported,
      ),
    );
    final details = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.location_on_rounded,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                controller.place.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 2),
              Text(
                '${coordinate(controller.place.latitude, 'N', 'S')}  '
                '${coordinate(controller.place.longitude, 'E', 'W')}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (controller.locationMessage != null &&
                  controller.locationState != LocationRequestState.located) ...[
                const SizedBox(height: 4),
                Text(
                  context.l10n.localizeNotice(controller.locationMessage!),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(
            context,
          ).colorScheme.primaryContainer.withValues(alpha: 0.34),
          borderRadius: BorderRadius.circular(16),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 500) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [details, const SizedBox(height: 12), button],
              );
            }
            return Row(
              children: [
                Expanded(child: details),
                const SizedBox(width: 16),
                button,
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ThemePresetSelector extends StatelessWidget {
  const _ThemePresetSelector({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentPreset = controller.themePreset;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.theme_preset_title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: AppThemePreset.values.map((preset) {
              final isSelected = preset == currentPreset;
              final previewTheme = buildTheme(dark: isDark, preset: preset);
              final primaryColor = previewTheme.colorScheme.primary;

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => controller.setThemePreset(preset),
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? primaryColor.withValues(alpha: 0.16)
                          : Theme.of(context).colorScheme.surfaceContainerHigh
                                .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? primaryColor
                            : Theme.of(
                                context,
                              ).colorScheme.outline.withValues(alpha: 0.25),
                        width: isSelected ? 1.8 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          preset.icon,
                          size: 16,
                          color: isSelected
                              ? primaryColor
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          switch (preset) {
                            AppThemePreset.deepSpace => context.l10n.theme_blue,
                            AppThemePreset.xuanPaper =>
                              context.l10n.theme_yellow,
                            AppThemePreset.purpleCelestial =>
                              context.l10n.theme_purple,
                            AppThemePreset.jadeBamboo =>
                              context.l10n.theme_green,
                            AppThemePreset.solarFlare => context.l10n.theme_red,
                            AppThemePreset.monokai =>
                              context.l10n.theme_monokai,
                            AppThemePreset.nord => context.l10n.theme_nord,
                            AppThemePreset.solarized =>
                              context.l10n.theme_solarized,
                            AppThemePreset.tokyoNight =>
                              context.l10n.theme_tokyo_night,
                            AppThemePreset.highContrast =>
                              context.l10n.theme_high_contrast,
                          },
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: isSelected
                                ? primaryColor
                                : Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _ThemeSwatches(
                          colors: [
                            previewTheme.colorScheme.primary,
                            previewTheme.colorScheme.secondary,
                            previewTheme.colorScheme.tertiary,
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _ThemeSwatches extends StatelessWidget {
  const _ThemeSwatches({required this.colors});

  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 28,
      height: 12,
      child: Stack(
        children: [
          for (var index = 0; index < colors.length; index++)
            Positioned(
              left: index * 8,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: colors[index],
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.surface,
                    width: 1.2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
