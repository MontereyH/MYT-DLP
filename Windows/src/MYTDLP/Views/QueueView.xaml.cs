using System.Collections.Specialized;
using System.ComponentModel;
using System.Windows;
using System.Windows.Controls;
using MYTDLP.Helpers;
using MYTDLPCore.Models;
using MYTDLPCore.Services;

namespace MYTDLP.Views;

public partial class QueueView : UserControl
{
    private DownloadManager _downloadManager = null!;
    private Action<AppTab> _navigateToTab = null!;

    public QueueView()
    {
        InitializeComponent();
    }

    public void Initialize(DownloadManager downloadManager, Action<AppTab> navigateToTab)
    {
        _downloadManager = downloadManager;
        _navigateToTab = navigateToTab;

        QueueItemsControl.ItemsSource = _downloadManager.Items;
        _downloadManager.PropertyChanged += OnDownloadManagerChanged;
        _downloadManager.Items.CollectionChanged += OnItemsChanged;

        RefreshHeaderAndVisibility();
    }

    private void OnDownloadManagerChanged(object? sender, PropertyChangedEventArgs e)
    {
        Dispatcher.Invoke(RefreshHeaderAndVisibility);
    }

    private void OnItemsChanged(object? sender, NotifyCollectionChangedEventArgs e)
    {
        Dispatcher.Invoke(RefreshHeaderAndVisibility);
    }

    private void RefreshHeaderAndVisibility()
    {
        ActiveCountText.Text = _downloadManager.ActiveCount.ToString();
        QueuedCountText.Text = _downloadManager.QueuedCount.ToString();
        DoneCountText.Text = _downloadManager.CompletedCount.ToString();
        FailedCountText.Text = _downloadManager.FailedCount.ToString();

        var hasActiveOrQueued = _downloadManager.ActiveCount > 0 || _downloadManager.QueuedCount > 0;
        CancelAllBtn.Visibility = hasActiveOrQueued ? Visibility.Visible : Visibility.Collapsed;
        ClearFinishedBtn.Visibility = _downloadManager.HasFinishedItems ? Visibility.Visible : Visibility.Collapsed;

        var isEmpty = _downloadManager.Items.Count == 0;
        EmptyStatePanel.Visibility = isEmpty ? Visibility.Visible : Visibility.Collapsed;
        QueueListScroller.Visibility = isEmpty ? Visibility.Collapsed : Visibility.Visible;
    }

    private void OnCancelAllClick(object sender, RoutedEventArgs e) => _downloadManager.CancelAll();
    private void OnClearFinishedClick(object sender, RoutedEventArgs e) => _downloadManager.ClearCompleted();
    private void OnGoToDownloadClick(object sender, RoutedEventArgs e) => _navigateToTab(AppTab.Download);
    private void OnOpenBatchClick(object sender, RoutedEventArgs e) => _navigateToTab(AppTab.Batch);

    private void OnOpenBatchFolderClick(object sender, RoutedEventArgs e)
    {
        if (sender is FrameworkElement { DataContext: DownloadItem item })
            ExplorerHelper.OpenFolder(item.DestinationFolder);
    }

    private void OnRevealClick(object sender, RoutedEventArgs e)
    {
        if (sender is FrameworkElement { DataContext: DownloadItem item })
            ExplorerHelper.RevealFileOrFolder(item.OutputFilePath, item.DestinationFolder);
    }

    private void OnCancelItemClick(object sender, RoutedEventArgs e)
    {
        if (sender is FrameworkElement { DataContext: DownloadItem item })
            _downloadManager.Cancel(item.Id);
    }

    private void OnRetryItemClick(object sender, RoutedEventArgs e)
    {
        if (sender is FrameworkElement { DataContext: DownloadItem item })
            _downloadManager.Retry(item.Id);
    }

    private void OnToggleLogClick(object sender, RoutedEventArgs e)
    {
        if (sender is FrameworkElement { DataContext: DownloadItem item })
            item.IsLogExpanded = !item.IsLogExpanded;
    }

    private void OnRemoveItemClick(object sender, RoutedEventArgs e)
    {
        if (sender is FrameworkElement { DataContext: DownloadItem item })
            _downloadManager.Remove(item.Id);
    }
}
