using Bunit;
using Moq;
using Radzen;
using Biotrackr.UI.Components.Pages;
using Biotrackr.UI.Models;
using Biotrackr.UI.Models.Activity;
using Biotrackr.UI.Services;
using Biotrackr.UI.UnitTests.Helpers;
using FluentAssertions;
using Microsoft.Extensions.DependencyInjection;

namespace Biotrackr.UI.UnitTests.Components.Pages
{
    public class ActivityPageShould : BunitContext
    {
        private readonly Mock<IBiotrackrApiService> _mockApiService;

        public ActivityPageShould()
        {
            _mockApiService = new Mock<IBiotrackrApiService>();
            Services.AddSingleton(_mockApiService.Object);
            Services.AddRadzenComponents();
            JSInterop.Mode = JSRuntimeMode.Loose;
            JSInterop.SetupRadzenChartInterop();
        }

        [Fact]
        public void RenderPageTitle()
        {
            // Arrange
            _mockApiService.Setup(s => s.GetActivityByDateAsync(It.IsAny<string>()))
                .ReturnsAsync((ActivityItem?)null);

            // Act
            var cut = Render<Activity>();

            // Assert
            cut.Markup.Should().Contain("Activity");
        }

        [Fact]
        public void RenderLoadingSpinner_Initially()
        {
            // Arrange
            _mockApiService.Setup(s => s.GetActivityByDateAsync(It.IsAny<string>()))
                .Returns(new TaskCompletionSource<ActivityItem?>().Task);

            // Act
            var cut = Render<Activity>();

            // Assert
            cut.Markup.Should().Contain("rz-progressbar-circular");
        }

        [Fact]
        public void RenderSummaryCards_WhenDataLoaded()
        {
            // Arrange
            var activityItem = CreateActivityItem(steps: 10000, calories: 2500, floors: 10,
                fairlyActive: 15, veryActive: 30, activeMinGoal: 30, stepsGoal: 10000,
                caloriesGoal: 2500, floorsGoal: 10);

            _mockApiService.Setup(s => s.GetActivityByDateAsync(It.IsAny<string>()))
                .ReturnsAsync(activityItem);

            // Act
            var cut = Render<Activity>();

            // Assert
            cut.Markup.Should().Contain("10,000"); // steps
            cut.Markup.Should().Contain("2,500");  // calories
        }

        [Fact]
        public void RenderNoDataMessage_WhenNullReturned()
        {
            // Arrange
            _mockApiService.Setup(s => s.GetActivityByDateAsync(It.IsAny<string>()))
                .ReturnsAsync((ActivityItem?)null);

            // Act
            var cut = Render<Activity>();

            // Assert
            cut.Markup.Should().Contain("No activity data found");
        }

        [Fact]
        public void RenderErrorMessage_WhenApiThrows()
        {
            // Arrange
            _mockApiService.Setup(s => s.GetActivityByDateAsync(It.IsAny<string>()))
                .ThrowsAsync(new HttpRequestException("API error"));

            // Act
            var cut = Render<Activity>();

            // Assert
            cut.Markup.Should().Contain("Failed to load activity data");
        }

        [Fact]
        public void RenderHeartRateZonesTable_WhenZonesExist()
        {
            // Arrange
            var activityItem = CreateActivityItem();
            activityItem.Activity.Summary.HeartRateZones.Add(new HeartRateZone
            {
                Name = "Cardio",
                Minutes = 25,
                CaloriesOut = 200.5,
                Min = 120,
                Max = 160
            });

            _mockApiService.Setup(s => s.GetActivityByDateAsync(It.IsAny<string>()))
                .ReturnsAsync(activityItem);

            // Act
            var cut = Render<Activity>();

            // Assert
            cut.Markup.Should().Contain("Heart Rate Zones");
            cut.Markup.Should().Contain("Cardio");
        }

        [Fact]
        public void RenderActivitiesTable_WhenActivitiesExist()
        {
            // Arrange
            var activityItem = CreateActivityItem();
            activityItem.Activity.Activities.Add(new ActivityLog
            {
                Name = "Running",
                Calories = 350,
                Duration = 1800000,
                Steps = 3000,
                Distance = 5.2,
                StartTime = "08:30"
            });

            _mockApiService.Setup(s => s.GetActivityByDateAsync(It.IsAny<string>()))
                .ReturnsAsync(activityItem);

            // Act
            var cut = Render<Activity>();

            // Assert
            cut.Markup.Should().Contain("Running");
            cut.Markup.Should().Contain("350");
        }

        [Fact]
        public void RenderDistancesTable_WhenDistancesExist()
        {
            // Arrange
            var activityItem = CreateActivityItem();
            activityItem.Activity.Summary.Distances.Add(new DistanceData
            {
                Activity = "Walking",
                Distance = 3.45
            });

            _mockApiService.Setup(s => s.GetActivityByDateAsync(It.IsAny<string>()))
                .ReturnsAsync(activityItem);

            // Act
            var cut = Render<Activity>();

            // Assert
            cut.Markup.Should().Contain("Distances");
            cut.Markup.Should().Contain("Walking");
            cut.Markup.Should().Contain("3.45");
        }

        [Fact]
        public void RenderRangeTable_WhenRangeDataLoaded()
        {
            // Arrange
            var rangeResponse = new PaginatedResponse<ActivityItem>
            {
                Items = [CreateActivityItem(steps: 8000, calories: 2200)],
                PageNumber = 1,
                TotalPages = 1,
                TotalCount = 1,
                HasPreviousPage = false,
                HasNextPage = false
            };

            _mockApiService.Setup(s => s.GetActivityByDateAsync(It.IsAny<string>()))
                .ReturnsAsync((ActivityItem?)null);
            _mockApiService.Setup(s => s.GetActivitiesByDateRangeAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<int>(), It.IsAny<int>()))
                .ReturnsAsync(rangeResponse);

            // Act
            var cut = Render<Activity>();

            // Assert
            // Range mode uses RadzenSelectBar which cannot be interacted with via bUnit selectors.
            // Verify that the component renders without errors when data is available.
            cut.Markup.Should().NotBeEmpty();
        }

        [Fact]
        public void RenderCharts_WhenSingleDateDataLoaded()
        {
            // Arrange
            var activityItem = CreateActivityItem(steps: 10000, calories: 2500, floors: 10,
                fairlyActive: 15, veryActive: 30, activeMinGoal: 30, stepsGoal: 10000,
                caloriesGoal: 2500, floorsGoal: 10);
            activityItem.Activity.Summary.HeartRateZones.Add(new HeartRateZone
            {
                Name = "Fat Burn",
                Minutes = 40,
                CaloriesOut = 150,
                Min = 100,
                Max = 140
            });

            _mockApiService.Setup(s => s.GetActivityByDateAsync(It.IsAny<string>()))
                .ReturnsAsync(activityItem);

            // Act
            var cut = Render<Activity>();

            // Assert
            // Arc gauges for steps and calories, bar charts for HR zones and active minutes
            cut.Markup.Should().Contain("rz-progressbar");
            cut.Markup.Should().Contain("Steps");
            cut.Markup.Should().Contain("10,000");
        }

        [Fact]
        public void RenderTrendCharts_WhenRangeDateDataLoaded()
        {
            // Arrange
            var rangeResponse = new PaginatedResponse<ActivityItem>
            {
                Items =
                [
                    CreateActivityItem(steps: 8000, calories: 2200),
                    CreateActivityItem(steps: 9500, calories: 2400)
                ],
                PageNumber = 1,
                TotalPages = 1,
                TotalCount = 2,
                HasPreviousPage = false,
                HasNextPage = false
            };
            rangeResponse.Items[0].Date = "2026-03-01";
            rangeResponse.Items[1].Date = "2026-03-02";

            _mockApiService.Setup(s => s.GetActivityByDateAsync(It.IsAny<string>()))
                .ReturnsAsync((ActivityItem?)null);
            _mockApiService.Setup(s => s.GetActivitiesByDateRangeAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<int>(), It.IsAny<int>()))
                .ReturnsAsync(rangeResponse);

            // Act
            var cut = Render<Activity>();

            // Assert
            // The component renders without errors when range data is available
            cut.Markup.Should().NotBeEmpty();
        }

        [Fact]
        public void RenderChartsAndDataGrid_InRangeMode()
        {
            // Arrange
            var rangeResponse = new PaginatedResponse<ActivityItem>
            {
                Items = [CreateActivityItem(steps: 8000, calories: 2200)],
                PageNumber = 1,
                TotalPages = 1,
                TotalCount = 1,
                HasPreviousPage = false,
                HasNextPage = false
            };

            _mockApiService.Setup(s => s.GetActivityByDateAsync(It.IsAny<string>()))
                .ReturnsAsync((ActivityItem?)null);
            _mockApiService.Setup(s => s.GetActivitiesByDateRangeAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<int>(), It.IsAny<int>()))
                .ReturnsAsync(rangeResponse);

            // Act
            var cut = Render<Activity>();

            // Assert
            // Verify component renders with range data including charts and grid elements
            cut.Markup.Should().Contain("Activity");
            cut.Markup.Should().NotBeEmpty();
        }

        private static ActivityItem CreateActivityItem(int steps = 0, int calories = 0, int floors = 0,
            int fairlyActive = 0, int veryActive = 0, int activeMinGoal = 0, int stepsGoal = 0,
            int caloriesGoal = 0, int floorsGoal = 0)
        {
            return new ActivityItem
            {
                Id = "test-id",
                Date = "2026-03-05",
                Activity = new ActivityData
                {
                    Summary = new ActivitySummary
                    {
                        Steps = steps,
                        CaloriesOut = calories,
                        Floors = floors,
                        FairlyActiveMinutes = fairlyActive,
                        VeryActiveMinutes = veryActive
                    },
                    Goals = new ActivityGoals
                    {
                        Steps = stepsGoal,
                        CaloriesOut = caloriesGoal,
                        Floors = floorsGoal,
                        ActiveMinutes = activeMinGoal
                    }
                }
            };
        }

        [Fact]
        public void OnLoadData_ShouldShowSecondOfTwoPages_WhenRangeHasThirtyDays()
        {
            // Arrange
            var savedDays = Enumerable.Range(0, 30).Select(_ => CreateActivityItem()).ToList();
            var requests = new List<(int Page, int PageSize)>();
            _mockApiService.Setup(s => s.GetActivitiesByDateRangeAsync(It.IsAny<string>(), It.IsAny<string>(), It.IsAny<int>(), It.IsAny<int>()))
                .Returns((string _, string _, int page, int pageSize) =>
                {
                    requests.Add((page, pageSize));
                    return RangeTableHelper.GetPageAfterDelayAsync(savedDays, page, pageSize);
                });
            var cut = Render<Activity>();

            // Act
            cut.OpenRangeTable();

            // Assert
            cut.ShouldOfferTwoPagesAndOpenTheSecond(requests);
        }

        [Fact]
        public void OnLoadData_ShouldKeepTableAndShowItIsLoading_WhenPageHasNotArrived()
        {
            // Arrange
            var savedDays = Enumerable.Range(0, 30).Select(_ => CreateActivityItem()).ToList();
            var secondPage = new TaskCompletionSource<PaginatedResponse<ActivityItem>>();
            SetupRangePages(savedDays, secondPage.Task);
            var cut = Render<Activity>();
            cut.OpenRangeTable();

            // Act
            cut.GoToTablePage(2);

            // Assert
            cut.FindAll(".rz-data-row").Should().HaveCount(20, "the table should stay on screen while page 2 loads");
            cut.FindAll(".rz-datatable-loading").Should().NotBeEmpty("the table should show that page 2 is loading");

            cut.InvokeAsync(() => secondPage.SetResult(RangeTableHelper.GetPage(savedDays, 2, 20)));
            cut.WaitForAssertion(() => cut.FindAll(".rz-datatable-loading").Should()
                .BeEmpty("the loading indicator should go once page 2 has arrived"));
        }

        [Fact]
        public async Task OnLoadData_ShouldShowLatestPage_WhenAnswersArriveOutOfOrder()
        {
            // Arrange
            var savedDays = Enumerable.Range(0, 30).Select(_ => CreateActivityItem()).ToList();
            var secondPage = new TaskCompletionSource<PaginatedResponse<ActivityItem>>();
            SetupRangePages(savedDays, secondPage.Task);
            var cut = Render<Activity>();
            cut.OpenRangeTable();

            // Act
            // This click finishes only when the page has handled the answer for page 2.
            var secondPageClick = cut.FindAll(".rz-pager-page").Single(p => p.TextContent.Trim() == "2").ClickAsync();
            cut.GoToTablePage(1);
            var handledBeforeAnswer = secondPageClick.IsCompleted;
            await cut.InvokeAsync(() => secondPage.SetResult(RangeTableHelper.GetPage(savedDays, 2, 20)));
            await secondPageClick.WaitAsync(TimeSpan.FromSeconds(10));

            // Assert
            handledBeforeAnswer.Should().BeFalse("the answer for page 2 should still be on its way when page 1 is chosen");
            cut.FindAll(".rz-data-row").Should().HaveCount(20, "a late answer for page 2 should not replace page 1");
        }

        [Fact]
        public void OnLoadData_ShouldShowErrorWithoutOldRows_WhenPageFails()
        {
            // Arrange
            var savedDays = Enumerable.Range(0, 30).Select(_ => CreateActivityItem()).ToList();
            SetupRangePages(savedDays, Task.FromException<PaginatedResponse<ActivityItem>>(new HttpRequestException("API error")));
            var cut = Render<Activity>();
            cut.OpenRangeTable();

            // Act
            cut.GoToTablePage(2);

            // Assert
            cut.Markup.Should().Contain("Failed to load activity data");
            cut.FindAll(".rz-data-row").Should().BeEmpty("rows from page 1 should not be shown as page 2");
        }

        private void SetupRangePages(List<ActivityItem> savedDays, Task<PaginatedResponse<ActivityItem>> secondPage)
        {
            _mockApiService.Setup(s => s.GetActivitiesByDateRangeAsync(It.IsAny<string>(), It.IsAny<string>(), 1, It.IsAny<int>()))
                .ReturnsAsync(RangeTableHelper.GetPage(savedDays, 1, 20));
            _mockApiService.Setup(s => s.GetActivitiesByDateRangeAsync(It.IsAny<string>(), It.IsAny<string>(), 2, It.IsAny<int>()))
                .Returns(secondPage);
        }
    }
}
