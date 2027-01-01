using AngleSharp.Dom;
using Biotrackr.UI.Models;
using Bunit;
using FluentAssertions;
using Microsoft.AspNetCore.Components;

namespace Biotrackr.UI.UnitTests.Helpers;

/// <summary>Drives the date range table on a data page the way a user would.</summary>
public static class RangeTableHelper
{
    /// <summary>
    /// Answers like the API, after a delay. An answer that is ready straight away never shows the
    /// loading state, which hides faults in how the table changes page.
    /// </summary>
    public static async Task<PaginatedResponse<T>> GetPageAfterDelayAsync<T>(IReadOnlyList<T> savedDays, int page, int pageSize)
    {
        await Task.Delay(50);
        return GetPage(savedDays, page, pageSize);
    }

    public static PaginatedResponse<T> GetPage<T>(IReadOnlyList<T> savedDays, int page, int pageSize) => new()
    {
        Items = savedDays.Skip((page - 1) * pageSize).Take(pageSize).ToList(),
        TotalCount = savedDays.Count,
        PageNumber = page,
        PageSize = pageSize
    };

    public static void OpenRangeTable<T>(this IRenderedComponent<T> cut) where T : IComponent
    {
        cut.ClickWhenShown("button, [role=button]", "Date Range");
        cut.ClickWhenShown("button", "Apply");
        cut.ClickWhenShown("[role=tab]", "Table");
        cut.WaitForAssertion(() => cut.FindAll(".rz-data-row").Should().NotBeEmpty("the Table tab should show rows"));
    }

    public static void GoToTablePage<T>(this IRenderedComponent<T> cut, int page) where T : IComponent
        => cut.ClickWhenShown(".rz-pager-page", page.ToString());

    public static void ShouldOfferTwoPagesAndOpenTheSecond<T>(this IRenderedComponent<T> cut, List<(int Page, int PageSize)> requests)
        where T : IComponent
    {
        cut.FindAll(".rz-data-row").Should().HaveCount(20, "the first page should hold 20 of the 30 days");
        cut.FindAll(".rz-pager-page").Select(p => p.TextContent.Trim()).Should()
            .Equal(["1", "2"], "30 days at 20 a page is exactly two pages");

        cut.GoToTablePage(2);

        cut.WaitForAssertion(() => cut.FindAll(".rz-data-row").Should()
            .HaveCount(10, "page 2 should show the last 10 of the 30 days, with the Table tab still open"));
        requests.Should().Equal([(1, 20), (2, 20)], "each page should be asked for once, 20 days at a time");
    }

    private static void ClickWhenShown<T>(this IRenderedComponent<T> cut, string selector, string text) where T : IComponent
    {
        IElement? Find() => cut.FindAll(selector).FirstOrDefault(e => e.TextContent.Trim() == text);

        cut.WaitForState(() => Find() is not null);
        Find()!.Click();
    }
}
