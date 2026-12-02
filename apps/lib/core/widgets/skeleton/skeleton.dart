/// Katalog widget skeleton loading aplikasi E-Ticket.
///
/// Import satu file ini untuk mendapatkan animasi (`AppShimmer`), primitif
/// (`SkeletonBox`, `SkeletonLine`, `SkeletonCircle`, `SkeletonCard`, ...),
/// komposit berbentuk komponen asli (`SkeletonEventCard`, `SkeletonOrderCard`,
/// ...), dan tata letak halaman (`SkeletonListLayout`).
///
/// Contoh pemakaian pada state loading:
///
/// ```dart
/// if (provider.isLoading) {
///   return const SkeletonBlock(
///     label: 'Memuat daftar event',
///     child: _EventListSkeleton(),
///   );
/// }
/// ```
library;

export 'app_shimmer.dart';
export 'skeleton_box.dart';
export 'skeleton_composites.dart';
export 'skeleton_pages.dart';
