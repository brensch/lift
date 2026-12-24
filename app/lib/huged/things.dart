/// What a year of lifting weighed, as something it would be silly to lift.
library;

import '../gen/copy.dart';
import '../share/sticker_words.dart' show grouped;
import '../theme/theme_spec.dart';
import 'package:flutter/painting.dart' show Color;

/// Each from what it weighs, near enough, in pounds, lightest first. Its
/// picture is the one in `hugedThings` by its name.
enum Thing {
  /// A concert grand.
  piano(1000),

  /// A dairy cow.
  cow(1400),

  /// Four hundred gallons, the tub, and them.
  hotTub(5500),

  /// A bull, African.
  elephant(13000),

  /// The achievement's (`GARAGE_FISH_FINGER_LB` in the core).
  fishFinger(18300),

  /// An average one: 12.5 tonnes.
  moai(27500),

  /// An average sarsen: 25 tons.
  stonehenge(50000),

  /// The most one may weigh, loaded, on an American highway.
  truck(80000),

  /// An orbiter with nothing in it.
  shuttle(172000),

  /// A big one.
  blueWhale(300000),

  /// A 747-400, empty.
  jumboJet(394000),
  spaceStation(925000),
  hundredElephants(1300000),

  /// General Sherman's trunk: 1,385 tons.
  tree(2770000),

  /// 2,500 cubic metres of water.
  pool(5500000),

  /// Three pounds each: as many as it takes, for a year lighter than a
  /// piano.
  chickens(3);

  final double pounds;
  const Thing(this.pounds);

  /// The heaviest that [pounds] is enough for; null for less than two
  /// chickens.
  static Thing? of(double pounds) {
    if (pounds < 2 * chickens.pounds) return null;
    return values.lastWhere(
      (thing) => thing != chickens && thing.pounds <= pounds,
      orElse: () => chickens,
    );
  }

  /// "That's a cow." and what is said of it, for a year of [pounds].
  String said(double pounds) {
    final c = copy.huged.things;
    final (name, joke) = switch (this) {
      piano => (c.piano.name, c.piano.joke),
      cow => (c.cow.name, c.cow.joke),
      hotTub => (c.hotTub.name, c.hotTub.joke),
      elephant => (c.elephant.name, c.elephant.joke),
      fishFinger => (c.fishFinger.name, c.fishFinger.joke),
      moai => (c.moai.name, c.moai.joke),
      stonehenge => (c.stonehenge.name, c.stonehenge.joke),
      truck => (c.truck.name, c.truck.joke),
      shuttle => (c.shuttle.name, c.shuttle.joke),
      blueWhale => (c.blueWhale.name, c.blueWhale.joke),
      jumboJet => (c.jumboJet.name, c.jumboJet.joke),
      spaceStation => (c.spaceStation.name, c.spaceStation.joke),
      hundredElephants => (c.hundredElephants.name, c.hundredElephants.joke),
      tree => (c.tree.name, c.tree.joke),
      pool => (c.pool.name, c.pool.joke),
      chickens => (c.chickens.name, c.chickens.joke),
    };
    return copy.huged.thing
        .replaceAll('{thing}', name)
        .replaceAll('{joke}', joke)
        .replaceAll('{n}', grouped(pounds ~/ chickens.pounds));
  }

  Color ground(Posters p) => switch (this) {
    piano || tree => p.pink,
    cow || stonehenge || blueWhale => p.sky,
    hotTub || elephant || pool => p.green,
    fishFinger || jumboJet => p.blue,
    moai || truck => p.orange,
    shuttle => p.black,
    spaceStation || chickens => p.violet,
    hundredElephants => p.paper,
  };
}
