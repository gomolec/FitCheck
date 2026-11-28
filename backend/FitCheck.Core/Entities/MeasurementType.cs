namespace FitCheck.Core.Entities;

public class MeasurementType
{
    public Guid Id { get; set; } = Guid.NewGuid();

    public string Name { get; set; } = string.Empty;

    public ICollection<GarmentMeasurement> GarmentMeasurements { get; set; }
        = new List<GarmentMeasurement>();
}