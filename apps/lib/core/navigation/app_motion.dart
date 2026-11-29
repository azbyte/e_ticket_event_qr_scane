/// Token animasi navigasi aplikasi.
///
/// Semua durasi dan kurva perpindahan halaman didefinisikan di satu tempat agar
/// karakter animasinya konsisten dan mudah disesuaikan. Nilainya sengaja
/// singkat (240–300 ms) supaya navigasi terasa responsif, bukan seperti
/// presentasi.
library;

import 'package:flutter/material.dart';

class AppMotion {
  AppMotion._();

  /// Halaman baru masuk (push) — mis. daftar acara → Detail Event.
  static const Duration pageForward = Duration(milliseconds: 280);

  /// Halaman lama kembali terlihat (pop). Sedikit lebih cepat agar tombol
  /// kembali terasa langsung merespons.
  static const Duration pageReverse = Duration(milliseconds: 240);

  /// Pergantian tab bottom navigation (Dashboard ↔ Scan QR ↔ Profil).
  static const Duration tabSwitch = Duration(milliseconds: 260);

  /// Kemunculan dialog/modal (fade + scale ringan).
  static const Duration dialog = Duration(milliseconds: 200);

  /// Pergantian konten pada tab berbasis `IndexedStack` (mis. tab Admin).
  static const Duration indexedTabFade = Duration(milliseconds: 180);

  /// Kurva masuk: cepat di awal, melambat di akhir.
  static const Curve enter = Curves.easeOutCubic;

  /// Kurva keluar/kembali: tidak "menabrak" di akhir.
  static const Curve exit = Curves.easeInCubic;

  /// Kurva untuk gerakan yang berjalan dua arah (mis. indikator tab).
  static const Curve emphasized = Curves.easeInOutCubic;

  /// Jarak geser halaman baru (fraksi lebar layar).
  ///
  /// Sengaja kecil (6 %) sehingga terasa sebagai "geser halus", bukan slide
  /// penuh yang membuat mata harus mengikuti objek jauh.
  static const double pageSlideOffset = 0.06;

  /// Jarak geser halaman lama saat tertutup (fraksi lebar layar).
  static const double pageExitSlideOffset = 0.03;

  /// Jarak geser konten saat pergantian tab (fraksi tinggi area isi).
  ///
  /// Diterapkan pada isi halaman saja oleh `OrganizerShell`, bukan pada seluruh
  /// halaman, sehingga bottom navigation tetap diam.
  static const double tabSlideOffset = 0.015;
}
