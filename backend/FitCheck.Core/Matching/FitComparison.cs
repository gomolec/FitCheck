using System.Text.Json.Serialization;

namespace FitCheck.Core.Matching;

[JsonConverter(typeof(JsonStringEnumConverter<FitComparisonStatus>))]
public enum FitComparisonStatus
{
    Compared,
    InsufficientMeasurements,
    CategoryMismatch
}

public sealed record FitComparison(
    FitComparisonStatus Status,
    int? Score,
    string? RequiredMeasurementTypeName,
    IReadOnlyList<FitDimension> Dimensions);

public sealed record FitDimension(
    string MeasurementTypeName,
    decimal CandidateCm,
    decimal ReferenceCm,
    decimal DifferenceCm,
    decimal ToleranceCm,
    bool WithinTolerance);
