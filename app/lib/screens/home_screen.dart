import 'package:flutter/material.dart';

import '../models/category_meta.dart';
import '../models/channel.dart';
import '../services/app_settings.dart';
import '../services/channel_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/channel_tile.dart';
import '../widgets/theme_mode_switch.dart';
import '../widgets/update_prompt.dart';
import 'player_screen.dart';

/// Curated order for the TV categories; anything unknown is appended.
const _categoryOrder = [
  'سراسری',
  'اخبار',
  'فیلم و سریال',
  'سرگرمی',
  'ورزشی',
  'کودک و نوجوان',
  'موزیک',
  'مستند',
  'مذهبی',
  'شبکه های جم',
  'پرشیانا',
  'اختصاصی تلوبیون',
  'استانی',
  'برون مرزی',
  'ترکی',
  'عربی',
  'کوردی',
  'افغانستان',
];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.repository});

  final ChannelRepository repository;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Channel>> _future;
  final _searchController = TextEditingController();
  String _query = '';
  String _category = allCategory;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.loadChannels();
    _refreshFromRemote();
    // Quietly look for a new release once the UI has settled.
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) checkForUpdates(context);
    });
  }

  /// Picks up channels published on GitHub since the last launch.
  Future<void> _refreshFromRemote() async {
    await _future;
    final fresh = await widget.repository.refreshFromRemote();
    if (fresh == null || !mounted) return;
    setState(() => _future = Future.value(fresh));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        width: 360,
        content: Text(
          'لیست شبکه‌ها به‌روز شد · ${faDigits(fresh.length)} شبکه',
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Channel> _filter(List<Channel> all, Set<String> favorites) {
    final q = _query.trim().toLowerCase();
    return all.where((c) {
      if (_category == favoritesCategory) {
        if (!favorites.contains(c.id)) return false;
      } else if (_category != allCategory && c.category != _category) {
        return false;
      }
      if (q.isEmpty) return true;
      return c.nameFa.toLowerCase().contains(q) ||
          c.nameEn.toLowerCase().contains(q) ||
          c.category.contains(q);
    }).toList();
  }

  void _open(Channel channel) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PlayerScreen(channel: channel)),
    );
  }

  void _setCategory(String c) => setState(() => _category = c);

  @override
  Widget build(BuildContext context) {
    final favorites = SettingsScope.of(context).favorites;
    return FutureBuilder<List<Channel>>(
      future: _future,
      builder: (context, snap) {
        // Keep showing the previous list while a refreshed one resolves.
        if (!snap.hasData && !snap.hasError) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError) {
          return Scaffold(
            body: _EmptyState(
              icon: Icons.error_outline_rounded,
              title: 'بارگذاری لیست شبکه‌ها ناموفق بود',
              body: '${snap.error}',
            ),
          );
        }

        final all = snap.data ?? const <Channel>[];
        final counts = <String, int>{};
        for (final c in all) {
          counts[c.category] = (counts[c.category] ?? 0) + 1;
        }
        final tv = counts.keys.where((c) => !CategoryMeta.isRadio(c)).toList()
          ..sort((a, b) {
            final ia = _categoryOrder.indexOf(a);
            final ib = _categoryOrder.indexOf(b);
            if (ia >= 0 && ib >= 0) return ia.compareTo(ib);
            if (ia >= 0) return -1;
            if (ib >= 0) return 1;
            return counts[b]!.compareTo(counts[a]!);
          });
        final radio = counts.keys.where(CategoryMeta.isRadio).toList()..sort();
        final categories = _Categories(
          total: all.length,
          favorites: all.where((c) => favorites.contains(c.id)).length,
          tv: tv,
          radio: radio,
          counts: counts,
        );
        final filtered = _filter(all, favorites);

        final content = _ChannelPane(
          categories: categories,
          channels: filtered,
          selected: _category,
          searchController: _searchController,
          onQuery: (v) => setState(() => _query = v),
          onCategory: _setCategory,
          onOpen: _open,
        );

        if (context.windowSize != WindowSize.expanded) {
          return Scaffold(body: content);
        }
        return Scaffold(
          body: Row(
            children: [
              _CategoryDrawer(
                categories: categories,
                selected: _category,
                onSelect: _setCategory,
              ),
              Expanded(child: content),
            ],
          ),
        );
      },
    );
  }
}

class _Categories {
  const _Categories({
    required this.total,
    required this.favorites,
    required this.tv,
    required this.radio,
    required this.counts,
  });

  final int total;
  final int favorites;
  final List<String> tv;
  final List<String> radio;
  final Map<String, int> counts;

  List<String> get all => [allCategory, favoritesCategory, ...tv, ...radio];
  int countOf(String c) => switch (c) {
    allCategory => total,
    favoritesCategory => favorites,
    _ => counts[c] ?? 0,
  };
}

// ─── Main pane ──────────────────────────────────────────────────────────────

class _ChannelPane extends StatelessWidget {
  const _ChannelPane({
    required this.categories,
    required this.channels,
    required this.selected,
    required this.searchController,
    required this.onQuery,
    required this.onCategory,
    required this.onOpen,
  });

  final _Categories categories;
  final List<Channel> channels;
  final String selected;
  final TextEditingController searchController;
  final ValueChanged<String> onQuery;
  final ValueChanged<String> onCategory;
  final ValueChanged<Channel> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = context.windowSize;
    final expanded = size == WindowSize.expanded;
    final hPad = size == WindowSize.compact ? 16.0 : 24.0;
    final title = selected == allCategory ? 'همه شبکه‌ها' : selected;

    final search = SearchBar(
      controller: searchController,
      hintText: 'جستجوی شبکه',
      leading: const Icon(Icons.search_rounded),
      onChanged: onQuery,
      trailing: [
        ListenableBuilder(
          listenable: searchController,
          builder: (context, _) => searchController.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'پاک کردن',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () {
                    searchController.clear();
                    onQuery('');
                  },
                ),
        ),
      ],
    );

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          if (expanded)
            SliverAppBar(
              pinned: true,
              toolbarHeight: 88,
              automaticallyImplyLeading: false,
              titleSpacing: hPad,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.headlineSmall),
                  Text(
                    '${faDigits(channels.length)} شبکه',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              actions: [
                SizedBox(width: 360, child: search),
                SizedBox(width: hPad),
              ],
            )
          else ...[
            SliverAppBar(
              floating: true,
              snap: true,
              toolbarHeight: 72,
              automaticallyImplyLeading: false,
              titleSpacing: hPad,
              title: const _Brand(),
              actions: [
                IconButton(
                  tooltip: 'بررسی به‌روزرسانی',
                  icon: const Icon(Icons.system_update_rounded),
                  onPressed: () => checkForUpdates(context, manual: true),
                ),
                const ThemeModeMenuButton(),
                SizedBox(width: hPad - 8),
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
                child: search,
              ),
            ),
            SliverToBoxAdapter(
              child: _CategoryChips(
                categories: categories,
                selected: selected,
                onSelect: onCategory,
                padding: hPad,
              ),
            ),
          ],
          if (selected == allCategory && searchController.text.isEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                hPad,
                expanded ? 4 : 16,
                hPad,
                expanded ? 24 : 0,
              ),
              sliver: SliverToBoxAdapter(
                child: _HeroBanner(categories: categories),
              ),
            ),
          if (!expanded)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 12),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(title, style: theme.textTheme.titleLarge),
                    ),
                    Text(
                      '${faDigits(channels.length)} شبکه',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (channels.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child:
                  selected == favoritesCategory && searchController.text.isEmpty
                  ? const _EmptyState(
                      icon: Icons.favorite_border_rounded,
                      title: 'هنوز شبکه‌ای را نشان نکرده‌اید',
                      body: 'روی آیکون قلب هر شبکه بزنید تا اینجا ظاهر شود.',
                    )
                  : const _EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'شبکه‌ای پیدا نشد',
                      body: 'عبارت دیگری را جستجو کنید یا دسته را تغییر دهید.',
                    ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 32),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: size == WindowSize.compact ? 200 : 220,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.92,
                ),
                itemCount: channels.length,
                itemBuilder: (context, i) => ChannelCard(
                  channel: channels[i],
                  onTap: () => onOpen(channels[i]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.categories});

  final _Categories categories;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = context.windowSize == WindowSize.compact;
    final radioCount = categories.radio.fold<int>(
      0,
      (sum, c) => sum + categories.countOf(c),
    );

    Widget stat(int value, String label) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            faDigits(value),
            style: theme.textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: brandGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7C3AED).withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Soft light bloom in the top corner.
          PositionedDirectional(
            top: -80,
            start: -60,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.22),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(compact ? 20 : 28),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: liveRed,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: liveRed.withValues(alpha: 0.8),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'پخش زنده',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'تلویزیون و رادیو، زنده و بی‌وقفه',
                        style:
                            (compact
                                    ? theme.textTheme.titleLarge
                                    : theme.textTheme.headlineSmall)
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'بهترین سورس هر شبکه به‌صورت خودکار انتخاب می‌شود.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          stat(categories.total, 'شبکه'),
                          stat(
                            categories.tv.length + categories.radio.length,
                            'دسته',
                          ),
                          if (radioCount > 0) stat(radioCount, 'رادیو'),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!compact) ...[
                  const SizedBox(width: 24),
                  Transform.rotate(
                    angle: -0.14,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.5),
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.3),
                            blurRadius: 24,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: Image.asset(
                          'assets/branding/mark.png',
                          width: 132,
                          height: 132,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.asset('assets/branding/mark.png', width: 40, height: 40),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Telelegion',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              'پخش زنده ماهواره',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CategoryChips extends StatelessWidget {
  const _CategoryChips({
    required this.categories,
    required this.selected,
    required this.onSelect,
    required this.padding,
  });

  final _Categories categories;
  final String selected;
  final ValueChanged<String> onSelect;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final list = categories.all;
    return SizedBox(
      height: 40,
      child: ListView.separated(
        padding: EdgeInsets.symmetric(horizontal: padding),
        scrollDirection: Axis.horizontal,
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final c = list[i];
          final isSelected = c == selected;
          return FilterChip(
            label: Text(c),
            selected: isSelected,
            showCheckmark: false,
            avatar: Icon(
              isSelected
                  ? CategoryMeta.of(c).selectedIcon
                  : CategoryMeta.of(c).icon,
              size: 18,
            ),
            onSelected: (_) => onSelect(c),
          );
        },
      ),
    );
  }
}

// ─── Standard navigation drawer (expanded windows) ──────────────────────────

class _CategoryDrawer extends StatelessWidget {
  const _CategoryDrawer({
    required this.categories,
    required this.selected,
    required this.onSelect,
  });

  final _Categories categories;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget item(String c, {String? label}) => _DrawerItem(
      meta: CategoryMeta.of(c),
      label: label ?? c,
      count: categories.countOf(c),
      selected: c == selected,
      onTap: () => onSelect(c),
    );

    Widget section(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );

    return SizedBox(
      width: 300,
      child: ColoredBox(
        color: theme.colorScheme.surfaceContainerLow,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 20, 24, 16),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _Brand(),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  children: [
                    item(allCategory, label: 'همه شبکه‌ها'),
                    item(favoritesCategory),
                    section('تلویزیون'),
                    for (final c in categories.tv) item(c),
                    if (categories.radio.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Divider(height: 24),
                      ),
                      section('رادیو'),
                      for (final c in categories.radio)
                        item(c, label: CategoryMeta.shortLabel(c)),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: ThemeModeSegmented(),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 8, 8),
                child: VersionAndUpdateRow(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.meta,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final CategoryMeta meta;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final fg = selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? scheme.primaryContainer : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 16, end: 20),
              child: Row(
                children: [
                  Icon(
                    selected ? meta.selectedIcon : meta.icon,
                    size: 22,
                    color: fg,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge?.copyWith(
                        color: fg,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    faDigits(count),
                    style: text.labelMedium?.copyWith(color: fg),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              body,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
