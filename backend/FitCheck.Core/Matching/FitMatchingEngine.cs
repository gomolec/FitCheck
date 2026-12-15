using FitCheck.Core.Entities;

namespace FitCheck.Core.Matching;

public static class FitMatchingEngine
{
    private static readonly MeasurementRule[] Tops =
    [
        new("ChestWidth", 2m, 3),
        new("SleeveLength", 3m, 1),
        new("WaistWidth", 2m, 1)
    ];

    private static readonly MeasurementRule[] Trousers =
    [
        new("WaistWidth", 1.5m, 3),
        new("HipWidth", 2m, 2),
        new("LegLength", 3m, 1)
    ];

    public static FitComparison Compare(Garment candidate, Garment reference)
    {
        var candidateRules = GetRules(candidate);
        var referenceRules = GetRules(reference);
        var bothCategorized = candidate.CategoryId != Category.UnspecifiedId &&
            reference.CategoryId != Category.UnspecifiedId;

        if ((bothCategorized && candidate.CategoryId != reference.CategoryId) ||
            (candidateRules != null && referenceRules != null && candidateRules != referenceRules))
        {
            return new(FitComparisonStatus.CategoryMismatch, null, null, []);
        }

        if (candidateRules == null || referenceRules == null)
            return new(FitComparisonStatus.InsufficientMeasurements, null, null, []);

        var dimensions = new List<FitDimension>();
        decimal weightedScore = 0;
        var totalWeight = 0;

        foreach (var rule in candidateRules)
        {
            var candidateMeasurement = GetMeasurement(candidate, rule.Name);
            var referenceMeasurement = GetMeasurement(reference, rule.Name);

            if (candidateMeasurement == null || referenceMeasurement == null ||
                candidateMeasurement.MeasurementTypeId != referenceMeasurement.MeasurementTypeId)
                continue;

            var difference = candidateMeasurement.ValueCm - referenceMeasurement.ValueCm;
            dimensions.Add(new(rule.Name, candidateMeasurement.ValueCm, referenceMeasurement.ValueCm,
                difference, rule.ToleranceCm, Math.Abs(difference) <= rule.ToleranceCm));

            var penalty = Math.Max(0, Math.Abs(difference) / rule.ToleranceCm - 1) / 2;
            weightedScore += 100 * Math.Max(0, 1 - penalty) * rule.Weight;
            totalWeight += rule.Weight;
        }

        var requiredMeasurement = candidateRules[0].Name;
        if (!dimensions.Any(dimension => dimension.MeasurementTypeName == requiredMeasurement))
            return new(FitComparisonStatus.InsufficientMeasurements, null, requiredMeasurement, dimensions);

        var score = (int)Math.Round(weightedScore / totalWeight, MidpointRounding.AwayFromZero);
        return new(FitComparisonStatus.Compared, score, requiredMeasurement, dimensions);
    }

    private static MeasurementRule[]? GetRules(Garment garment)
    {
        if (garment.CategoryId != Category.UnspecifiedId)
        {
            return garment.Category.Name switch
            {
                "Spodnie" => Trousers,
                "Bluzy" or "Koszulki" or "Koszule" or "Kurtki" or "Swetry" => Tops,
                _ => null
            };
        }

        // Older garments can lack a category. Use the measurement set only if it identifies one family.
        var hasTopMeasurements = GetMeasurement(garment, "ChestWidth") != null ||
            GetMeasurement(garment, "SleeveLength") != null;
        var hasTrouserMeasurements = GetMeasurement(garment, "HipWidth") != null ||
            GetMeasurement(garment, "LegLength") != null;

        if (hasTopMeasurements == hasTrouserMeasurements)
            return null;

        return hasTopMeasurements ? Tops : Trousers;
    }

    private static GarmentMeasurement? GetMeasurement(Garment garment, string measurementTypeName)
    {
        var matches = garment.Measurements
            .Where(m => m.MeasurementType.Name == measurementTypeName && m.ValueCm > 0)
            .Take(2)
            .ToArray();

        return matches.Length == 1 ? matches[0] : null;
    }

    private sealed record MeasurementRule(string Name, decimal ToleranceCm, int Weight);
}
