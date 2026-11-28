namespace FitCheck.Core.Entities;

public class GarmentShareCode
{
    public Guid Id { get; set; } = Guid.NewGuid();

    public Guid GarmentId { get; set; }
    public Garment Garment { get; set; } = null!;

    public string Code { get; set; } = string.Empty;

    public bool IsActive { get; set; } = true;

    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public DateTime? ExpiresAt { get; set; }
}