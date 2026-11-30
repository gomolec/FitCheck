using System.ComponentModel.DataAnnotations;

namespace FitCheck.Api.DTOs.Garments;

public class CreateGarmentRequest
{
    [StringLength(150)]
    public string? Name { get; set; }

    public Guid CategoryId { get; set; }

    [StringLength(50)]
    public string? SizeLabel { get; set; }

    [StringLength(1000)]
    public string? ImageUrl { get; set; }

    public List<GarmentMeasurementRequest> Measurements { get; set; } = new();
}

public class GarmentMeasurementRequest
{
    public Guid MeasurementTypeId { get; set; }

    [Range(typeof(decimal), "0.01", "999999")]
    public decimal ValueCm { get; set; }
}

public class GarmentResponse
{
    public Guid Id { get; set; }
    public Guid CategoryId { get; set; }
    public string? Name { get; set; }
    public string? SizeLabel { get; set; }
    public string? ImageUrl { get; set; }
    public DateTime CreatedAt { get; set; }

    public List<GarmentMeasurementResponse> Measurements { get; set; } = new();
}

public class GarmentMeasurementResponse
{
    public Guid Id { get; set; }
    public Guid MeasurementTypeId { get; set; }
    public string MeasurementTypeName { get; set; } = string.Empty;
    public decimal ValueCm { get; set; }
}