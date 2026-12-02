import 'package:equatable/equatable.dart';

/// `meta.pagination` from the API collection envelope (API_SPECIFICATION §2).
class PageMeta extends Equatable {
  const PageMeta({required this.currentPage, required this.lastPage, required this.perPage, required this.total});

  factory PageMeta.fromJson(Map<String, dynamic> json) => PageMeta(
        currentPage: json['current_page'] as int,
        lastPage: json['last_page'] as int,
        perPage: json['per_page'] as int,
        total: json['total'] as int,
      );

  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;

  bool get hasMore => currentPage < lastPage;

  @override
  List<Object?> get props => [currentPage, lastPage, perPage, total];
}

class Page<T> extends Equatable {
  const Page({required this.items, required this.meta});

  final List<T> items;
  final PageMeta meta;

  @override
  List<Object?> get props => [items, meta];
}
