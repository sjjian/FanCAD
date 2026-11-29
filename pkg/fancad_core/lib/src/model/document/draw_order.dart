/// Reorders a block's entity list by an explicit draw order.
///
/// A CAD drawing keeps each block's entities in draw order: later entries are
/// painted on top. `SORTENTSTABLE` overrides that natural order by pairing an
/// entity handle with a sort handle; an entity not in the table keeps its own
/// handle as the sort key. Sorting once, at import, means the model, the
/// renderer and the file writers all see one order and none of them has to
/// carry a second table.
library;

/// Orders [ids] by [sortKeys], falling back to [naturalKey] for entities the
/// table did not mention.
///
/// Ties keep their original relative position, so a partially populated table
/// cannot shuffle the entities it does not name.
List<int> orderByDrawOrder(
  List<int> ids,
  Map<int, int> sortKeys, {
  required int Function(int id) naturalKey,
}) {
  if (ids.length < 2 || sortKeys.isEmpty) return List<int>.of(ids);
  final entries =
      [
        for (var i = 0; i < ids.length; i++)
          (id: ids[i], key: sortKeys[ids[i]] ?? naturalKey(ids[i]), index: i),
      ]..sort((a, b) {
        final byKey = a.key.compareTo(b.key);
        return byKey != 0 ? byKey : a.index.compareTo(b.index);
      });
  return [for (final entry in entries) entry.id];
}
