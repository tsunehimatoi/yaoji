/// Observer height and measured station pressure.
class AtmosphericConditions {
  const AtmosphericConditions({
    this.pressureHpa = 1013.25,
    this.altitudeMeters = 0,
  });

  final double pressureHpa;
  final double altitudeMeters;

  AtmosphericConditions copyWith({
    double? pressureHpa,
    double? altitudeMeters,
  }) {
    return AtmosphericConditions(
      pressureHpa: pressureHpa ?? this.pressureHpa,
      altitudeMeters: altitudeMeters ?? this.altitudeMeters,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AtmosphericConditions &&
      other.pressureHpa == pressureHpa &&
      other.altitudeMeters == altitudeMeters;

  @override
  int get hashCode => Object.hash(pressureHpa, altitudeMeters);
}
