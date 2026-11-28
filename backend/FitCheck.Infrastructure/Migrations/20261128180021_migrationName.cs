using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace FitCheck.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class migrationName : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "garment_share_codes",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uuid", nullable: false),
                    GarmentId = table.Column<Guid>(type: "uuid", nullable: false),
                    Code = table.Column<string>(type: "character varying(8)", maxLength: 8, nullable: false),
                    IsActive = table.Column<bool>(type: "boolean", nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    ExpiresAt = table.Column<DateTime>(type: "timestamp with time zone", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_garment_share_codes", x => x.Id);
                    table.ForeignKey(
                        name: "FK_garment_share_codes_garments_GarmentId",
                        column: x => x.GarmentId,
                        principalTable: "garments",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_garment_share_codes_Code",
                table: "garment_share_codes",
                column: "Code",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_garment_share_codes_GarmentId",
                table: "garment_share_codes",
                column: "GarmentId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "garment_share_codes");
        }
    }
}
