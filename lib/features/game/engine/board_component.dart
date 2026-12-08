import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'ludo_logic.dart';
import 'ludo_game.dart';

class BoardComponent extends PositionComponent with HasGameRef<LudoGame> {
  static const int gridSize = 15;
  late double tileSize;
  late double boardSize;

  // Maps shared track index (0–51) → board centre pixel
  final Map<int, Vector2> sharedTilePositions = {};

  // Maps colour → { home-column step (0–5) → board centre pixel }
  final Map<PlayerColor, Map<int, Vector2>> homeColumnPositions = {};

  // Maps colour → list of 4 home-base centre pixels (where pawns wait)
  final Map<PlayerColor, List<Vector2>> homePawnPositions = {};

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    boardSize = gameRef.size.x;
    tileSize  = boardSize / gridSize;
    size      = Vector2.all(boardSize);
    _computeTilePositions();
  }

  // -------------------------------------------------------
  // Position computation
  // -------------------------------------------------------

  void _computeTilePositions() {
    final path = _buildOuterPath();
    for (int i = 0; i < path.length; i++) {
      final cell = path[i];
      // FIX (issue 1): use tileCentre() everywhere so every shared-track
      // position is the pixel centre of its cell, not the top-left corner.
      sharedTilePositions[i] = _tileCentre(cell[0], cell[1]);
    }
    _buildHomeColumns();
    _buildHomeAreas();
  }

  /// Returns the pixel centre of the tile at (row, col).
  Vector2 _tileCentre(int row, int col) {
    return Vector2(
      col * tileSize + tileSize / 2,
      row * tileSize + tileSize / 2,
    );
  }

  // -------------------------------------------------------
  // Shared outer path (52 tiles, clockwise; per-color relative 0–50)
  //
  // Index 0 = [6,1]  → Red   entry (left arm, top row, adjacent to red TL)
  // Index 13 = [1,8] → Green entry (top arm, right col, adjacent to green TR)
  // Index 26 = [8,13]→ Yellow entry (right arm, bottom row, adjacent to yellow BR)
  // Index 39 = [13,6]→ Blue  entry (bottom arm, left col, adjacent to blue BL)
  //
  // FIX: the loop previously closed from [7,0] straight back to [6,1],
  // leaving only 51 tiles. [6,0] is the 52nd tile and the track is now
  // geometrically continuous; without it, sharedTilePositions[51] was
  // null and any pawn mapping to index 51 crashed (the logic uses % 52).
  // -------------------------------------------------------
  List<List<int>> _buildOuterPath() {
  return const [
    // --- Red Entry & Left Arm Top going RIGHT (row 6, cols 1→6) ---
    [6,1],  // Index 0  ← Red Entry
    [6,2], [6,3], [6,4], [6,5],

    // --- Green Arm Left going UP (cols 6, rows 5→0) ---
    [5,6], [4,6], [3,6], [2,6], [1,6], [0,6],

    // --- Top Edge Cross (row 0, col 7) ---
    [0,7],

    // --- Green Arm Right going DOWN (col 8, rows 0→5) ---
    [0,8], // Index 13 ← Green Entry
    [1,8], [2,8], [3,8], [4,8], [5,8],

    // --- Yellow Arm Top going RIGHT (row 6, cols 9→14) ---
    [6,9], [6,10], [6,11], [6,12], [6,13], [6,14],

    // --- Right Edge Cross (row 7, col 14) ---
    [7,14],

    // --- Yellow Arm Bottom going LEFT (row 8, cols 14→9) ---
    [8,14], // Index 26 ← Yellow Entry
    [8,13], [8,12], [8,11], [8,10], [8,9],

    // --- Blue Arm Right going DOWN (col 8, rows 9→14) ---
    [9,8], [10,8], [11,8], [12,8], [13,8], [14,8],

    // --- Bottom Edge Cross (row 14, col 7) ---
    [14,7],

    // --- Blue Arm Left going UP (col 6, rows 14→9) ---
    [14,6], // Index 39 ← Blue Entry
    [13,6], [12,6], [11,6], [10,6], [9,6],

    // --- Red Arm Bottom going LEFT (row 8, cols 5→0) ---
    [8,5], [8,4], [8,3], [8,2], [8,1], [8,0],

    // --- Left Edge Cross (row 7, col 0) ---
    [7,0],

    // --- Close the loop (row 6, col 0) → wraps back to index 0 ---
    [6,0], // Index 51
  ];
}

  // -------------------------------------------------------
  // Home columns (the coloured straight to the centre)
  // Each colour has 6 steps (logical positions 51–56).
  // Step 0 is the first tile entering from the shared track;
  // step 5 leads into the centre finish triangle.
  // -------------------------------------------------------
  void _buildHomeColumns() {
  // Red: enters from left edge row 7, moves RIGHT into center
  homeColumnPositions[PlayerColor.red] = {
    for (int i = 0; i < 6; i++) i: _tileCentre(7, 1 + i), // cols 1→6
  };

  // Green: enters from top edge col 7, moves DOWN into center
  homeColumnPositions[PlayerColor.green] = {
    for (int i = 0; i < 6; i++) i: _tileCentre(1 + i, 7), // rows 1→6
  };

  // Yellow: enters from right edge row 7, moves LEFT into center
  homeColumnPositions[PlayerColor.yellow] = {
    for (int i = 0; i < 6; i++) i: _tileCentre(7, 13 - i), // cols 13→8
  };

  // Blue: enters from bottom edge col 7, moves UP into center
  homeColumnPositions[PlayerColor.blue] = {
    for (int i = 0; i < 6; i++) i: _tileCentre(13 - i, 7), // rows 13→8
  };
}

  // -------------------------------------------------------
  // Home areas (the coloured quadrants where pawns start)
  // 4 pawns arranged in a 2×2 grid, each centred in its own
  // quarter of the white square plate (±0.9t from centre).
  // -------------------------------------------------------

  /// Pixel position at (row, col) measured in TILES from the board
  /// origin (not snapped to the tile grid).
  Vector2 _pixel(double row, double col) =>
      Vector2(col * tileSize, row * tileSize);

  void _buildHomeAreas() {
    // White plate is 3.6t wide, centred at (qRow+3, qCol+3) of its quadrant;
    // each slot sits at ±0.9t (a quarter-plate) from that centre.
    const double d = 0.9;

    final centers = <PlayerColor, (int, int)>{
      PlayerColor.red:    (0, 0),
      PlayerColor.green:  (0, 9),
      PlayerColor.yellow: (9, 9),
      PlayerColor.blue:   (9, 0),
    };

    for (final entry in centers.entries) {
      final (qRow, qCol) = entry.value;
      final cRow = (qRow + 3).toDouble();
      final cCol = (qCol + 3).toDouble();
      homePawnPositions[entry.key] = [
        _pixel(cRow - d, cCol - d), _pixel(cRow - d, cCol + d),
        _pixel(cRow + d, cCol - d), _pixel(cRow + d, cCol + d),
      ];
    }
  }

  // -------------------------------------------------------
  // Public API used by PawnComponent
  // -------------------------------------------------------

  /// Returns the pixel centre position for a pawn given its
  /// logical state. PawnComponent subtracts radius to place
  /// the circle centred on this point.
  Vector2 positionForPawn(PlayerColor color, int pawnIndex, int logicalPos) {
    // In home base
    if (logicalPos == -1) {
      return homePawnPositions[color]![pawnIndex];
    }

    // In home column (steps 0–5 mapped to logical 51–56)
    if (logicalPos >= LudoLogic.homeColumnStart &&
        logicalPos < LudoLogic.finishedPosition) {
      final step = logicalPos - LudoLogic.homeColumnStart;
      return homeColumnPositions[color]![step]!;
    }

    // Finished — placed inside their respective center triangle quadrant
    if (logicalPos == LudoLogic.finishedPosition) {
      final centerOffset = boardSize / 2;
      final variance = tileSize * 0.9; // Place pawns toward the outer edge of the triangle
      final indexOffset = pawnIndex * tileSize * 0.45; // Stack 4 pawns in a small line

      switch (color) {
        case PlayerColor.red:
          return Vector2(centerOffset - variance, centerOffset + indexOffset);
        case PlayerColor.green:
          return Vector2(centerOffset - indexOffset, centerOffset - variance);
        case PlayerColor.yellow:
          return Vector2(centerOffset + variance, centerOffset - indexOffset);
        case PlayerColor.blue:
          return Vector2(centerOffset + indexOffset, centerOffset + variance);
      }
    }

    // On the shared track
    final sharedIdx = LudoLogic.sharedTile(color, logicalPos);
    if (sharedIdx == null) {
      // Fallback: shouldn't happen, but return centre rather than crash
      return Vector2(boardSize / 2, boardSize / 2);
    }
    return sharedTilePositions[sharedIdx]!;
  }

  // -------------------------------------------------------
  // Rendering — classic 4-quadrant Ludo look
  // (paint only; no position math below this line)
  // -------------------------------------------------------

  static const Map<PlayerColor, Color> _palette = {
    PlayerColor.red:    Color(0xFFE53935),
    PlayerColor.green:  Color(0xFF43A047),
    PlayerColor.yellow: Color(0xFFFDD835),
    PlayerColor.blue:   Color(0xFF1E88E5),
  };

  static const Map<PlayerColor, int> _quadrantRow = {
    PlayerColor.red:    0,
    PlayerColor.green:   0,
    PlayerColor.yellow: 9,
    PlayerColor.blue:   9,
  };

  static const Map<PlayerColor, int> _quadrantCol = {
    PlayerColor.red:    0,
    PlayerColor.green:   9,
    PlayerColor.yellow: 9,
    PlayerColor.blue:   0,
  };

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    _drawBoard(canvas);
  }

  void _drawBoard(Canvas canvas) {
    final t = tileSize;

    // White background
    canvas.drawRect(
        Rect.fromLTWH(0, 0, boardSize, boardSize), Paint()..color = Colors.white);

    // Solid colour quadrants (6×6 each): red TL, green TR, yellow BR, blue BL
    for (final color in PlayerColor.values) {
      _drawQuadrant(canvas, _quadrantRow[color]!, _quadrantCol[color]!,
          _palette[color]!);
    }

    // White cross (the track area)
    canvas.drawRect(Rect.fromLTWH(0, 6 * t, boardSize, 3 * t),
        Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromLTWH(6 * t, 0, 3 * t, boardSize),
        Paint()..color = Colors.white);

    // Shared-track tiles: white squares with a thin grey outline
    const gridStroke = Color(0xFF9E9E9E);
    for (final pos in sharedTilePositions.values) {
      _drawTile(canvas, pos, Colors.white, gridStroke);
    }

    // Coloured runs: only the entry/start square + the 6 home-column tiles.
    for (final color in PlayerColor.values) {
      final entry = LudoLogic.entryTile[color]!;
      _drawTile(canvas, sharedTilePositions[entry]!, _palette[color]!, gridStroke);
      for (final pos in homeColumnPositions[color]!.values) {
        _drawTile(canvas, pos, _palette[color]!, gridStroke);
      }
    }

    // Centre finish triangles
    _drawCenterTriangles(canvas);

    // Home bases: white plate with 4 outlined token slots
    _drawHomeBases(canvas);

    // Safe-square stars (entry squares get an arrow instead)
    _drawSafeTileStars(canvas);

    // Entry arrows
    _drawEntryArrows(canvas);

    // Board border
    final border = Paint()
      ..color       = const Color(0xFF616161)
      ..style       = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(Rect.fromLTWH(0, 0, boardSize, boardSize), border);
  }

  /// Draws one full grid cell centred on [center].
  void _drawTile(Canvas canvas, Vector2 center, Color fill, Color stroke) {
    final rect = Rect.fromCenter(
      center: Offset(center.x, center.y),
      width:  tileSize,
      height: tileSize,
    );
    canvas.drawRect(rect, Paint()..color = fill);
    canvas.drawRect(
      rect,
      Paint()
        ..color       = stroke
        ..style       = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  void _drawQuadrant(Canvas canvas, int row, int col, Color color) {
    canvas.drawRect(
      Rect.fromLTWH(col * tileSize, row * tileSize, tileSize * 6, tileSize * 6),
      Paint()..color = color,
    );
  }

  /// White square plate inside each quadrant with 4 outlined token slots,
  /// sitting exactly on the existing homePawnPositions so pawns land in them.
  void _drawHomeBases(Canvas canvas) {
    for (final color in PlayerColor.values) {
      final row   = _quadrantRow[color]!;
      final col   = _quadrantCol[color]!;
      final strong = _palette[color]!;
      final plateCenter = Offset((col + 3) * tileSize, (row + 3) * tileSize);

      // White square plate (classic Ludo base)
      final plateRadius = tileSize * 1.8;
      final plateRect = Rect.fromCenter(
        center: plateCenter,
        width:  plateRadius * 2,
        height: plateRadius * 2,
      );
      canvas.drawRect(plateRect, Paint()..color = Colors.white);
      canvas.drawRect(
        plateRect,
        Paint()
          ..color       = strong
          ..style       = PaintingStyle.stroke
          ..strokeWidth = tileSize * 0.08,
      );

      // 4 token slots (centres = the home pawn slot positions)
      for (final slot in homePawnPositions[color]!) {
        final slotCenter = Offset(slot.x, slot.y);
        canvas.drawCircle(
            slotCenter, tileSize * 0.38, Paint()..color = Colors.white);
        canvas.drawCircle(
          slotCenter,
          tileSize * 0.38,
          Paint()
            ..color       = strong
            ..style       = PaintingStyle.stroke
            ..strokeWidth = tileSize * 0.08,
        );
      }
    }
  }

  void _drawCenterTriangles(Canvas canvas) {
    final cx = boardSize / 2;
    final cy = boardSize / 2;
    // The triangles fill exactly the central 3×3 block (6t..9t), so each
    // outer corner coincides with the adjacent quadrant's corner — no
    // overlap into the quadrants.
    final t  = tileSize * 1.5;

    // Triangle colours match the home column that feeds them:
    // top ← green, right ← yellow, bottom ← blue, left ← red.
    final colors = [
      const Color(0xFF43A047), // Green  (top)
      const Color(0xFFFDD835), // Yellow (right)
      const Color(0xFF1E88E5), // Blue   (bottom)
      const Color(0xFFE53935), // Red    (left)
    ];

    // Each triangle shares the center point (cx,cy) and its two outer corners
    // are the INNER corners of the adjacent quadrants:
    // - Green (top)       : corners (cx-t, cy-t) and (cx+t, cy-t)  [quadrant TR & TL inner corners]
    // - Yellow (right)    : corners (cx+t, cy-t) and (cx+t, cy+t)  [quadrant TR & BR inner corners]
    // - Blue (bottom)     : corners (cx+t, cy+t) and (cx-t, cy+t)  [quadrant BR & BL inner corners]
    // - Red (left)        : corners (cx-t, cy+t) and (cx-t, cy-t)  [quadrant BL & TL inner corners]
    final triangles = [
      [Offset(cx, cy), Offset(cx - t, cy - t), Offset(cx + t, cy - t)],
      [Offset(cx, cy), Offset(cx + t, cy - t), Offset(cx + t, cy + t)],
      [Offset(cx, cy), Offset(cx + t, cy + t), Offset(cx - t, cy + t)],
      [Offset(cx, cy), Offset(cx - t, cy + t), Offset(cx - t, cy - t)],
    ];

    for (int i = 0; i < 4; i++) {
      final path = Path()
        ..moveTo(triangles[i][0].dx, triangles[i][0].dy)
        ..lineTo(triangles[i][1].dx, triangles[i][1].dy)
        ..lineTo(triangles[i][2].dx, triangles[i][2].dy)
        ..close();
      canvas.drawPath(path, Paint()..color = colors[i]);
    }
  }

  /// Stars on the 4 non-entry safe tiles. Entry safe tiles (0/13/26/39)
  /// get a direction arrow instead. Stars are neutral dark grey.
  void _drawSafeTileStars(Canvas canvas) {
    const starColor = Color(0xFF424242);

    for (final idx in LudoLogic.safeTiles) {
      if (LudoLogic.entryTile.containsValue(idx)) continue; // arrow instead
      final pos = sharedTilePositions[idx];
      if (pos == null) continue;

      final tp = TextPainter(
        text: TextSpan(
          text: '★',
          style: TextStyle(fontSize: tileSize * 0.6, color: starColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(pos.x - tp.width / 2, pos.y - tp.height / 2),
      );
    }
  }

  /// Colored arrow on the white mouth tile at the base of each home
  /// column (the outer-track tile where pawns turn into their lane),
  /// pointing inward toward the center, matching the lane's colour.
  void _drawEntryArrows(Canvas canvas) {
    for (final color in PlayerColor.values) {
      final arrowPaint = Paint()..color = _palette[color]!;

      // Mouth tile = last shared-track square before the home column
      // (relative position 50 for every colour).
      final entry = LudoLogic.entryTile[color]!;
      final mouthIdx = (entry + 50) % 52;
      final pos = sharedTilePositions[mouthIdx]!;
      final c = Offset(pos.x, pos.y);
      final s = tileSize * 0.32;

      final Offset tip;
      final Offset b1;
      final Offset b2;
      switch (color) {
        case PlayerColor.red: // travels right (toward center)
          tip = c + Offset(s, 0);
          b1  = c + Offset(-s * 0.7, -s * 0.8);
          b2  = c + Offset(-s * 0.7,  s * 0.8);
        case PlayerColor.green: // travels down (toward center)
          tip = c + Offset(0, s);
          b1  = c + Offset(-s * 0.8, -s * 0.7);
          b2  = c + Offset( s * 0.8, -s * 0.7);
        case PlayerColor.yellow: // travels left (toward center)
          tip = c + Offset(-s, 0);
          b1  = c + Offset( s * 0.7, -s * 0.8);
          b2  = c + Offset( s * 0.7,  s * 0.8);
        case PlayerColor.blue: // travels up (toward center)
          tip = c + Offset(0, -s);
          b1  = c + Offset(-s * 0.8,  s * 0.7);
          b2  = c + Offset( s * 0.8,  s * 0.7);
      }

      final path = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(b1.dx, b1.dy)
        ..lineTo(b2.dx, b2.dy)
        ..close();
      canvas.drawPath(path, arrowPaint);
    }
  }
}
