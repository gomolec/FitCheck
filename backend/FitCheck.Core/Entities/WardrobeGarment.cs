namespace FitCheck.Core.Entities;

public class WardrobeGarment
{
    public Guid WardrobeId { get; set; }
    public Wardrobe Wardrobe { get; set; } = null!;

    public Guid GarmentId { get; set; }
    public Garment Garment { get; set; } = null!;

    public DateTime AddedAt { get; set; } = DateTime.UtcNow;
}