import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'data/library_store.dart';

final libraryStoreProvider = FutureProvider<LibraryStore>((ref) async {
  final directory = await getApplicationSupportDirectory();
  final store = await LibraryStore.open(
    Directory(p.join(directory.path, 'library')),
  );
  if (ref.mounted) {
    ref.onDispose(store.close);
  } else {
    await store.close();
  }
  return store;
});

class LibraryRevision extends Notifier<int> {
  @override
  int build() => 0;
  void changed() => state++;
}

final libraryRevisionProvider = NotifierProvider<LibraryRevision, int>(
  LibraryRevision.new,
);
void notifyLibraryChanged(WidgetRef ref) =>
    ref.read(libraryRevisionProvider.notifier).changed();

typedef VaultChoice = ({String id, String name});
typedef Catalog = ({
  LibraryStore store,
  List<VaultChoice> choices,
  String active,
});
final catalogProvider = FutureProvider<Catalog>((ref) async {
  final store = await ref.watch(libraryStoreProvider.future);
  final choices = await store.vaults();
  return (
    store: store,
    choices: [
      for (final v in choices)
        (id: v['id'] as String, name: v['name'] as String),
    ],
    active: await store.activeVault(),
  );
});
