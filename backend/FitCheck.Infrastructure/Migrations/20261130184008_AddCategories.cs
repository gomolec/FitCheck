using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace FitCheck.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddCategories : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "categories",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    name = table.Column<string>(type: "character varying", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_categories", x => x.id);
                });

            migrationBuilder.InsertData(
                table: "categories",
                columns: new[] { "id", "name" },
                values: new object[] { new Guid("e858197a-5bdd-4f7d-98cf-bb6ab80e8b90"), "Bez kategorii" });

            migrationBuilder.AddColumn<Guid>(
                name: "category_id",
                table: "garments",
                type: "uuid",
                nullable: false,
                defaultValue: new Guid("e858197a-5bdd-4f7d-98cf-bb6ab80e8b90"));

            migrationBuilder.Sql("""ALTER TABLE garments ALTER COLUMN category_id DROP DEFAULT;""");

            migrationBuilder.CreateIndex(
                name: "IX_garments_category_id",
                table: "garments",
                column: "category_id");

            migrationBuilder.AddForeignKey(
                name: "FK_garments_categories_category_id",
                table: "garments",
                column: "category_id",
                principalTable: "categories",
                principalColumn: "id",
                onDelete: ReferentialAction.Restrict);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_garments_categories_category_id",
                table: "garments");

            migrationBuilder.DropTable(
                name: "categories");

            migrationBuilder.DropIndex(
                name: "IX_garments_category_id",
                table: "garments");

            migrationBuilder.DropColumn(
                name: "category_id",
                table: "garments");
        }
    }
}
