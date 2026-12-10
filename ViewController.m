#import "ViewController.h"

extern UIView *ESPOverlayCreate(CGRect frame);
extern void ESP_SetEnabled(int on);
extern void ESP_SetMaxDist(int meters);
extern int  ESP_IsReady(void);

@interface ViewController ()
@property (nonatomic, strong) UIView *overlay;
@property (nonatomic, strong) UILabel *status;
@property (nonatomic, strong) UISlider *dist;
@end

@implementation ViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithWhite:0.06 alpha:1.0];

    /* 背景栅格，方便看出透视框在动 */
    UIView *grid = [[UIView alloc] initWithFrame:self.view.bounds];
    grid.userInteractionEnabled = NO;
    grid.backgroundColor = [UIColor clearColor];
    grid.layer.borderColor = [UIColor colorWithWhite:0.25 alpha:1].CGColor;
    grid.layer.borderWidth = 1;
    grid.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:grid];

    /* 透视层：铺满、不吃触摸 */
    self.overlay = ESPOverlayCreate(self.view.bounds);
    self.overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.overlay];

    [self buildPanel];
}

- (void)buildPanel {
    CGFloat w = 250, h = 190;
    UIView *panel = [[UIView alloc] initWithFrame:CGRectMake(16,
        self.view.bounds.size.height - h - 40, w, h)];
    panel.backgroundColor = [UIColor colorWithWhite:0.12 alpha:0.92];
    panel.layer.cornerRadius = 12;
    panel.autoresizingMask = UIViewAutoresizingFlexibleTopMargin;
    [self.view addSubview:panel];

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(14, 10, w - 28, 22)];
    title.text = @"ESP 演示（模拟数据）";
    title.font = [UIFont boldSystemFontOfSize:14];
    title.textColor = UIColor.whiteColor;
    [panel addSubview:title];

    UILabel *sw = [[UILabel alloc] initWithFrame:CGRectMake(14, 40, 120, 24)];
    sw.text = @"开关";
    sw.font = [UIFont systemFontOfSize:13];
    sw.textColor = UIColor.lightGrayColor;
    [panel addSubview:sw];

    UISwitch *toggle = [[UISwitch alloc] initWithFrame:CGRectMake(w - 66, 36, 51, 31)];
    toggle.on = YES;
    [toggle addTarget:self action:@selector(toggleChanged:) forControlEvents:UIControlEventValueChanged];
    [panel addSubview:toggle];

    UILabel *dl = [[UILabel alloc] initWithFrame:CGRectMake(14, 82, 120, 24)];
    dl.text = @"距离上限 400m";
    dl.tag = 100;
    dl.font = [UIFont systemFontOfSize:13];
    dl.textColor = UIColor.lightGrayColor;
    [panel addSubview:dl];

    self.dist = [[UISlider alloc] initWithFrame:CGRectMake(14, 110, w - 28, 30)];
    self.dist.minimumValue = 50;
    self.dist.maximumValue = 900;
    self.dist.value = 400;
    [self.dist addTarget:self action:@selector(distChanged:) forControlEvents:UIControlEventValueChanged];
    [panel addSubview:self.dist];

    self.status = [[UILabel alloc] initWithFrame:CGRectMake(14, 148, w - 28, 30)];
    self.status.font = [UIFont monospacedSystemFontOfSize:10 weight:UIFontWeightRegular];
    self.status.textColor = UIColor.systemGreenColor;
    self.status.numberOfLines = 2;
    self.status.text = @"数据源：本地模拟";
    [panel addSubview:self.status];
}

- (void)toggleChanged:(UISwitch *)s {
    ESP_SetEnabled(s.isOn);
    self.overlay.hidden = !s.isOn;
}

- (void)distChanged:(UISlider *)s {
    int m = (int)s.value;
    ESP_SetMaxDist(m);
    UILabel *l = [self.view viewWithTag:100];
    l.text = [NSString stringWithFormat:@"距离上限 %dm", m];
}

@end
