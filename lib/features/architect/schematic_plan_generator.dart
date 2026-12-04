import 'dart:math' as math;

/// A room in a schematic architectural study, measured in metres.
class PlanRoom {
  const PlanRoom({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  final String id;
  final String name;
  final double x;
  final double y;
  final double width;
  final double height;

  double get area => width * height;

  PlanRoom copyWith({
    double? x,
    double? y,
    double? width,
    double? height,
  }) => PlanRoom(
    id: id,
    name: name,
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    height: height ?? this.height,
  );
}

/// A local, deterministic schematic plan. This is not an execution drawing.
class SchematicFloorPlan {
  const SchematicFloorPlan({
    required this.siteWidth,
    required this.siteLength,
    required this.rooms,
  });

  final double siteWidth;
  final double siteLength;
  final List<PlanRoom> rooms;

  double get totalRoomArea =>
      rooms.fold<double>(0, (sum, room) => sum + room.area);

  List<String> validate() {
    final errors = <String>[];
    if (!siteWidth.isFinite || !siteWidth <= 0) {
      errors.add('La largeur du terrain doit être positive.');
    }
    if (!siteLength.isFinite || !siteLength <= 0) {
      errors.add('La longueur du terrain doit être positive.');
    }
    for (final room in rooms) {
      if (room.width <= 0 || room.height <= 0) {
        errors.add('La pièce « ${room.name} » a des dimensions invalides.');
      }
      if (room.x < 0 || room.y < 0 ||
          room.x + room.width > siteWidth + 1e-8 ||
          room.y + room.height > siteLength + 1e-8) {
        errors.add('La pièce « ${room.name} » dépasse l’enveloppe du terrain.');
      }
    }
    for (var i = 0; i < rooms.length; i++) {
      for (var j = i + 1; j < rooms.length; j++) {
        if (_overlaps(rooms[i], rooms[j])) {
          errors.add('Les pièces « ${rooms[i].name} » et « ${rooms[j].name} » se chevauchent.');
        }
      }
    }
    return errors;
  }

  static bool _overlaps(PlanRoom a, PlanRoom b) {
    const epsilon = 1e-8;
    return a.x < b.x + b.width - epsilon &&
        a.x + a.width > b.x + epsilon &&
        a.y < b.y + b.height - epsilon &&
        a.y + a.height > b.y + epsilon;
  }
}

/// Produces a deterministic conceptual arrangement using a simple grid.
/// This deliberately does not claim code-compliant architectural design.
class SchematicPlanGenerator {
  const SchematicPlanGenerator();

  SchematicFloorPlan generate({
    required double siteWidth,
    required double siteLength,
    required List<String> roomNames,
    int columns = 2,
    double coverageRatio = 0.72,
  }) {
    if (!siteWidth.isFinite || siteWidth <= 0 ||
        !siteLength.isFinite || siteLength <= 0) {
      throw ArgumentError('Les dimensions du terrain doivent être positives.');
    }
    if (roomNames.isEmpty) {
      throw ArgumentError('Ajoutez au moins une pièce au programme.');
    }
    if (columns < 1 || columns > roomNames.length) {
      throw ArgumentError('Le nombre de colonnes est invalide.');
    }
    if (!coverageRatio.isFinite || coverageRatio <= 0 || coverageRatio > 1) {
      throw ArgumentError.value(coverageRatio, 'coverageRatio');
    }

    final rows = (roomNames.length / columns).ceil();
    final buildingWidth = siteWidth * math.sqrt(coverageRatio);
    final buildingLength = siteLength * math.sqrt(coverageRatio);
    final cellWidth = buildingWidth / columns;
    final cellHeight = buildingLength / rows;
    final rooms = <PlanRoom>[];

    for (var index = 0; index < roomNames.length; index++) {
      final row = index ~/ columns;
      final column = index % columns;
      rooms.add(PlanRoom(
        id: 'room-${index + 1}',
        name: roomNames[index],
        x: column * cellWidth,
        y: row * cellHeight,
        width: cellWidth,
        height: cellHeight,
      ));
    }

    return SchematicFloorPlan(
      siteWidth: siteWidth,
      siteLength: siteLength,
      rooms: List.unmodifiable(rooms),
    );
  }
}
