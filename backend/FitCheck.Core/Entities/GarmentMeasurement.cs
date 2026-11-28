namespace FitCheck.Core.Entities;

public class GarmentMeasurement
{
    public Guid Id { get; set; } = Guid.NewGuid();

    public Guid GarmentId { get; set; }

    public Garment Garment { get; set; } = null!;

    public Guid MeasurementTypeId { get; set; }

    public MeasurementType MeasurementType { get; set; } = null!;

    public decimal ValueCm { get; set; }
}