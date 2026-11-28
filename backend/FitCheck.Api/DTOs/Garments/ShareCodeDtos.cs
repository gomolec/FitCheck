
using System.ComponentModel.DataAnnotations;

namespace FitCheck.Api.DTOs.Garments;

public class CreateShareCodeRequest
{
    // Null = kod bez daty wygaśnięcia.
    // Dozwolony zakres: 1–365 dni.
    [Range(1, 365)]
    public int? ExpiresInDays { get; set; }
}

public class UpdateShareCodeStatusRequest
{
    public bool IsActive { get; set; }
}

public class ShareCodeResponse
{
    public Guid Id { get; set; }
    public Guid GarmentId { get; set; }
    public string Code { get; set; } = string.Empty;
    public bool IsActive { get; set; }
    public DateTime CreatedAt { get; set; }
    public DateTime? ExpiresAt { get; set; }
    public bool IsExpired { get; set; }
}

public class SharedGarmentResponse
{
    public Guid Id { get; set; }
    public string? Name { get; set; }
    public string? SizeLabel { get; set; }

    public List<SharedGarmentMeasurementResponse> Measurements
        { get; set; } = new();
}

public class SharedGarmentMeasurementResponse
{
    public string MeasurementTypeName { get; set; } = string.Empty;
    public decimal ValueCm { get; set; }
}
