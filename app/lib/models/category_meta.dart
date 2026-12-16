import 'package:flutter/material.dart';

/// Pseudo-category meaning "no filter".
const String allCategory = 'همه';

/// Pseudo-category for the user's favorite channels.
const String favoritesCategory = 'علاقه‌مندی‌ها';

class CategoryMeta {
  const CategoryMeta(this.icon, this.selectedIcon);

  final IconData icon;
  final IconData selectedIcon;

  static const _fallback = CategoryMeta(
    Icons.live_tv_outlined,
    Icons.live_tv_rounded,
  );

  static const _byName = <String, CategoryMeta>{
    allCategory: CategoryMeta(Icons.apps_outlined, Icons.apps_rounded),
    favoritesCategory: CategoryMeta(
      Icons.favorite_border_rounded,
      Icons.favorite_rounded,
    ),
    'سراسری': CategoryMeta(Icons.tv_outlined, Icons.tv_rounded),
    'اخبار': CategoryMeta(Icons.newspaper_outlined, Icons.newspaper_rounded),
    'فیلم و سریال': CategoryMeta(Icons.movie_outlined, Icons.movie_rounded),
    'سرگرمی': CategoryMeta(
      Icons.celebration_outlined,
      Icons.celebration_rounded,
    ),
    'ورزشی': CategoryMeta(
      Icons.sports_soccer_outlined,
      Icons.sports_soccer_rounded,
    ),
    'کودک و نوجوان': CategoryMeta(
      Icons.child_care_outlined,
      Icons.child_care_rounded,
    ),
    'موزیک': CategoryMeta(Icons.music_note_outlined, Icons.music_note_rounded),
    'مستند': CategoryMeta(Icons.forest_outlined, Icons.forest_rounded),
    'مذهبی': CategoryMeta(Icons.mosque_outlined, Icons.mosque_rounded),
    'استانی': CategoryMeta(Icons.map_outlined, Icons.map_rounded),
    'شبکه های جم': CategoryMeta(Icons.diamond_outlined, Icons.diamond_rounded),
    'پرشیانا': CategoryMeta(Icons.public_outlined, Icons.public_rounded),
    'اختصاصی تلوبیون': CategoryMeta(
      Icons.star_outline_rounded,
      Icons.star_rounded,
    ),
    'برون مرزی': CategoryMeta(
      Icons.satellite_alt_outlined,
      Icons.satellite_alt_rounded,
    ),
    'ترکی': CategoryMeta(Icons.translate_outlined, Icons.translate_rounded),
    'عربی': CategoryMeta(Icons.translate_outlined, Icons.translate_rounded),
    'کوردی': CategoryMeta(Icons.translate_outlined, Icons.translate_rounded),
    'افغانستان': CategoryMeta(Icons.flag_outlined, Icons.flag_rounded),
  };

  static CategoryMeta of(String category) {
    if (isRadio(category)) {
      return const CategoryMeta(Icons.radio_outlined, Icons.radio_rounded);
    }
    return _byName[category] ?? _fallback;
  }

  static bool isRadio(String category) => category.startsWith('رادیو');

  /// "رادیو - موزیک" → "موزیک" (used under the radio section header).
  static String shortLabel(String category) {
    if (!isRadio(category)) return category;
    final i = category.indexOf('-');
    return i < 0 ? category : category.substring(i + 1).trim();
  }
}

String faDigits(Object n) {
  const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  return n.toString().replaceAllMapped(
    RegExp(r'\d'),
    (m) => fa[int.parse(m[0]!)],
  );
}

String regionLabel(String region) => switch (region) {
  'iran' => 'ایران',
  'worldwide' => 'بین‌المللی',
  _ => 'عمومی',
};
