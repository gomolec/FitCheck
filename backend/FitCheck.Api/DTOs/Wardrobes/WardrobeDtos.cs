
using System.ComponentModel.DataAnnotations;

namespace FitCheck.Api.DTOs.Wardrobes;

public class CreateWardrobeRequest
{
    [Required]
    [StringLength(100, MinimumLength = 1)]
    public string Name { get; set; } = string.Empty;
}

public class UpdateWardrobeRequest
{
    [Required]
    [StringLength(100, MinimumLength = 1)]
    public string Name { get; set; } = string.Empty;
}

public class WardrobeResponse
{
    public Guid Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public DateTime CreatedAt { get; set; }
    public int GarmentCount { get; set; }
}
