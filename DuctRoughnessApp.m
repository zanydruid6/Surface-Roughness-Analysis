classdef DuctRoughnessApp < matlab.apps.AppBase
% =========================================================================
% Pancreatic Duct  |  Surface Roughness Analyser  
% Tampere University  —  Hafizur Rahman Chowdhury
    properties (Access = public)
        UIFigure        matlab.ui.Figure
        LblFile         matlab.ui.control.Label
        BtnAdd          matlab.ui.control.Button
        BtnRun          matlab.ui.control.Button
        BtnROI          matlab.ui.control.Button
        BtnSaveCSV      matlab.ui.control.Button
        TxtLog          matlab.ui.control.TextArea
        SpinSeg         matlab.ui.control.Spinner
        SpinSmooth      matlab.ui.control.Spinner
        EdiVox          matlab.ui.control.EditField
        DropCmap        matlab.ui.control.DropDown
        EdiOut          matlab.ui.control.EditField
        Cards           cell          % 14 value labels
        TabGroup        matlab.ui.container.TabGroup
        Ax3D            matlab.ui.control.UIAxes
        AxHeat          matlab.ui.control.UIAxes
        AxStat          matlab.ui.control.UIAxes
        AxProf          matlab.ui.control.UIAxes
        AxH1            matlab.ui.control.UIAxes
        AxH2            matlab.ui.control.UIAxes
        AxH3            matlab.ui.control.UIAxes
        FilePath        char
        Mesh            struct
        Stats           struct
        GlobalCLim      double        % [lo hi] shared across full & ROI heatmaps
        LastROIMask     logical       % saved selFaceMask from previous ROI session
    end

    % ======================================================================
    methods (Access = private)

    % ── UI construction ────────────────────────────────────────────────────
    function build(app)
        SC = get(0,'ScreenSize');
        W = 1280; H = 820;
        app.UIFigure = uifigure( ...
            'Name','Roughness Analysis', ...
            'Position',[round((SC(3)-W)/2) round((SC(4)-H)/2) W H], ...
            'Color',[1.00 1.00 1.00]);

        % colours
        BG = [1.00 1.00 1.00];
        PN = [0.95 0.95 0.96];
        P2 = [0.90 0.91 0.93];
        AC = [0.28 0.55 0.88];
        GN = [0.14 0.68 0.48];
        TX = [0.12 0.12 0.14];
        SB = [0.38 0.40 0.44];
        BT = [0.85 0.86 0.88];
        F  = 'Arial';
        LH = H - 72;

        % title bar
        uilabel(app.UIFigure,'Text','Roughness Analysis', ...
            'Position',[10 H-44 400 32],'FontName',F,'FontSize',16, ...
            'FontWeight','bold','FontColor',TX,'BackgroundColor',BG);

        % ── LEFT PANEL  x=8 w=236 ─────────────────────────────────────────
        % Built BOTTOM-UP so nothing overflows or overlaps.
        % Fixed absolute y coords; log at bottom, cards above, buttons above that.
        LP = 236;
        lp = uipanel(app.UIFigure,'Position',[8 8 LP LH], ...
            'BackgroundColor',PN,'BorderType','none');
        PW = LP-16;   % usable inner width

        % ── LOG  y=4..82 ─────────────────────────────────────────────────
        logH = 80;
        lop = uipanel(lp,'Position',[0 4 LP logH], ...
            'BackgroundColor',PN,'BorderType','none');
        uibutton(lop,'push','Text','Clear', ...
            'Position',[LP-52 logH-20 46 16], ...
            'BackgroundColor',BT,'FontColor',TX,'FontName',F,'FontSize',7, ...
            'ButtonPushedFcn',@(~,~)set(app.TxtLog,'Value',{''}));
        app.TxtLog = uitextarea(lop, ...
            'Value',{'Ready. Add file, press Run.'}, ...
            'Position',[4 4 LP-8 logH-26], ...
            'BackgroundColor',P2,'FontColor',[0.05 0.45 0.15], ...
            'FontName','Courier New','FontSize',8,'Editable',false);

        % ── RESULT CARDS  y=88..340  (7 rows x 2 cols = 14 cards) ────────
        uilabel(lp,'Text','RESULTS', ...
            'Position',[8 342 PW 16], ...
            'FontName',F,'FontSize',9,'FontWeight','bold', ...
            'FontColor',AC,'BackgroundColor',PN);

        mnames = {'Ra (um)','Rq (um)','Rmax (um)','Rt (um)', ...
                  'Rsk','Rku','SV mm-1','R index', ...
                  'Area mm2','Vol mm3','Asm mm2', ...
                  'Voxels','Rp (um)','Rv (um)'};
        CH=26; GAP=2; PAD=6; MID=4;
        CW = floor((LP - 2*PAD - MID) / 2);
        LW = floor(CW * 0.53);
        VW = CW - LW;
        app.Cards = cell(1,14);
        for k = 1:14
            ck = mod(k-1,2);
            rk = floor((k-1)/2);
            cx = PAD + ck*(CW+MID);
            cy = 88 + rk*(CH+GAP);
            uipanel(lp,'Position',[cx cy CW CH], ...
                'BackgroundColor',P2,'BorderType','none');
            uilabel(lp,'Text',mnames{k}, ...
                'Position',[cx+3 cy+1 LW-3 CH-2], ...
                'FontName',F,'FontSize',7,'FontColor',SB, ...
                'BackgroundColor',P2,'HorizontalAlignment','left', ...
                'VerticalAlignment','center','WordWrap','off');
            app.Cards{k} = uilabel(lp,'Text','--', ...
                'Position',[cx+LW cy+1 VW CH-2], ...
                'FontName',F,'FontSize',9,'FontWeight','bold', ...
                'FontColor',AC,'BackgroundColor',P2, ...
                'HorizontalAlignment','right','VerticalAlignment','center', ...
                'WordWrap','off');
        end

        % ── SETTINGS  y=370..570 ─────────────────────────────────────────
        % Each row: 12px label + 22px control + 6px gap = 40px
        uilabel(lp,'Text','SETTINGS', ...
            'Position',[8 572 PW 16], ...
            'FontName',F,'FontSize',9,'FontWeight','bold', ...
            'FontColor',SB,'BackgroundColor',PN);

        % Segment label
        uilabel(lp,'Text','Segment label', ...
            'Position',[8 556 PW 13],'FontName',F,'FontSize',7, ...
            'FontColor',SB,'BackgroundColor',PN);
        app.SpinSeg = uispinner(lp,'Value',1,'Limits',[1 20],'Step',1, ...
            'Position',[8 532 PW 22], ...
            'BackgroundColor',[1 1 1],'FontColor',TX,'FontName',F);

        % Voxel size
        uilabel(lp,'Text','Voxel size mm (fallback)', ...
            'Position',[8 518 PW 13],'FontName',F,'FontSize',7, ...
            'FontColor',SB,'BackgroundColor',PN);
        app.EdiVox = uieditfield(lp,'text','Value','0.018', ...
            'Position',[8 494 PW 22], ...
            'BackgroundColor',[1 1 1],'FontColor',TX,'FontName',F);

        % Smoothing
        uilabel(lp,'Text','Smoothing iterations', ...
            'Position',[8 480 PW 13],'FontName',F,'FontSize',7, ...
            'FontColor',SB,'BackgroundColor',PN);
        app.SpinSmooth = uispinner(lp,'Value',8,'Limits',[1 30],'Step',1, ...
            'Position',[8 456 PW 22], ...
            'BackgroundColor',[1 1 1],'FontColor',TX,'FontName',F);

        % Colormap
        uilabel(lp,'Text','Heatmap colour', ...
            'Position',[8 442 PW 13],'FontName',F,'FontSize',7, ...
            'FontColor',SB,'BackgroundColor',PN);
        app.DropCmap = uidropdown(lp, ...
            'Items',{'jet','turbo','parula','hot','cool'},'Value','jet', ...
            'Position',[8 418 PW 22], ...
            'BackgroundColor',[1 1 1],'FontColor',TX,'FontName',F);

        % Output folder
        uilabel(lp,'Text','Output folder', ...
            'Position',[8 404 PW 13],'FontName',F,'FontSize',7, ...
            'FontColor',SB,'BackgroundColor',PN);
        app.EdiOut = uieditfield(lp,'text', ...
            'Value',fullfile(pwd,'CRS_Results'), ...
            'Position',[8 380 PW-32 22], ...
            'BackgroundColor',[1 1 1],'FontColor',TX,'FontName',F);
        uibutton(lp,'push','Text','...', ...
            'Position',[PW-20 380 30 22], ...
            'BackgroundColor',BT,'FontColor',TX,'FontName',F,'FontSize',9, ...
            'ButtonPushedFcn',@(~,~)app.cbOutDir());

        % ── ACTIONS  y=600..LH ───────────────────────────────────────────
        uilabel(lp,'Text','ANALYSE', ...
            'Position',[8 LH-24 PW 16], ...
            'FontName',F,'FontSize',9,'FontWeight','bold', ...
            'FontColor',GN,'BackgroundColor',PN);

        app.LblFile = uilabel(lp,'Text','No file loaded', ...
            'Position',[8 LH-46 PW 18], ...
            'FontName',F,'FontSize',8,'FontColor',SB, ...
            'BackgroundColor',P2,'HorizontalAlignment','center');

        app.BtnAdd = uibutton(lp,'push','Text','+ Add .seg.nrrd File', ...
            'Position',[8 LH-76 PW 26], ...
            'BackgroundColor',AC,'FontColor',[1 1 1], ...
            'FontName',F,'FontWeight','bold','FontSize',10, ...
            'ButtonPushedFcn',@(~,~)app.cbAdd());

        app.BtnRun = uibutton(lp,'push','Text','▶  Run Full Analysis', ...
            'Position',[8 LH-110 PW 30], ...
            'BackgroundColor',GN,'FontColor',[1 1 1], ...
            'FontName',F,'FontWeight','bold','FontSize',11, ...
            'ButtonPushedFcn',@(~,~)app.cbRun());

        app.BtnROI = uibutton(lp,'push','Text','◈  ROI Analysis', ...
            'Position',[8 LH-144 PW 28], ...
            'BackgroundColor',BT,'FontColor',TX, ...
            'FontName',F,'FontSize',10, ...
            'ButtonPushedFcn',@(~,~)app.cbROI());

        app.BtnSaveCSV = uibutton(lp,'push','Text','Save CSV', ...
            'Position',[8 LH-174 PW 26], ...
            'BackgroundColor',AC,'FontColor',[1 1 1], ...
            'FontName',F,'FontWeight','bold','FontSize',9, ...
            'ButtonPushedFcn',@(~,~)app.cbCSV());

        % ── RIGHT: plot tabs ───────────────────────────────────────────────
        RX = 252; RW = W - RX - 8;
        app.TabGroup = uitabgroup(app.UIFigure, ...
            'Position',[RX 8 RW LH]);
        TBG = [1.00 1.00 1.00];
        AH  = LH - 36;

        function ax = mkax(tab,bg,xc,yc,zc)
            ax = uiaxes(tab,'Position',[4 4 RW-14 AH], ...
                'Color',bg,'XColor',xc,'YColor',yc,'ZColor',zc,'GridColor',xc);
        end

        t1 = uitab(app.TabGroup,'Title','3D Model',   'BackgroundColor',TBG);
        t2 = uitab(app.TabGroup,'Title','3D Heatmap', 'BackgroundColor',TBG);
        t3 = uitab(app.TabGroup,'Title','Statistics', 'BackgroundColor',TBG);
        t4 = uitab(app.TabGroup,'Title','Profile',    'BackgroundColor',TBG);
        t5 = uitab(app.TabGroup,'Title','Heightmaps', 'BackgroundColor',TBG);

        app.Ax3D  = mkax(t1,P2,SB,SB,SB);
        app.AxHeat= mkax(t2,P2,SB,SB,SB);
        app.AxStat= mkax(t3,P2,SB,SB,SB);
        app.AxProf= mkax(t4,P2,SB,SB,SB);

        HW = floor((RW-22)/3);
        app.AxH1 = uiaxes(t5,'Position',[4       4 HW AH],'Color',[1 1 1],'XColor',SB,'YColor',SB);
        app.AxH2 = uiaxes(t5,'Position',[HW+10   4 HW AH],'Color',[1 1 1],'XColor',SB,'YColor',SB);
        app.AxH3 = uiaxes(t5,'Position',[2*HW+16 4 HW AH],'Color',[1 1 1],'XColor',SB,'YColor',SB);

        for ax = {app.Ax3D,app.AxHeat,app.AxStat,app.AxProf, ...
                  app.AxH1,app.AxH2,app.AxH3}
            title(ax{1},'Run analysis to populate', ...
                'Color',SB,'FontName',F,'FontSize',9);
        end
    end % build

    % ======================================================================
    %  CALLBACKS
    % ======================================================================
    function cbAdd(app)
        [fn,fp] = uigetfile( ...
            {'*.nrrd;*.seg.nrrd','NRRD files';'*.*','All'}, ...
            'Select .seg.nrrd file');
        if isequal(fn,0); return; end
        app.FilePath = fullfile(fp,fn);
        nm = fn;
        if numel(nm) > 36; nm = ['...' nm(end-33:end)]; end
        app.LblFile.Text = nm;
        app.lg(sprintf('File: %s',fn));
    end

    function cbOutDir(app)
        d = uigetdir(app.EdiOut.Value,'Output folder');
        if ~isequal(d,0); app.EdiOut.Value = d; end
    end

    function cbRun(app)
        if isempty(app.FilePath)
            uialert(app.UIFigure,'Add a .seg.nrrd file first.','No File');
            return;
        end
        app.GlobalCLim  = [];   % reset so full-duct draw sets a fresh scale
        app.LastROIMask = logical([]);   % clear saved selection for new specimen
        app.lg(sprintf('Analysing: %s',app.LblFile.Text));
        try
            mesh  = app.runAnalysis(app.FilePath);
            app.Mesh = mesh;
            stats = app.calcMetrics(mesh, true(size(mesh.V,1),1));
            app.Stats = stats;
            app.fillCards(stats);
            app.drawNorm(mesh);
            app.drawHeat(mesh,stats,[]);
            app.drawStat(stats);
            app.drawProf(mesh,stats);
            app.drawHM(mesh);
            app.lg('Done.');
        catch ME
            app.lg(sprintf('ERROR: %s',ME.message));
            uialert(app.UIFigure,ME.message,'Error');
        end
    end

    % ── ROI: click 4 points, select by camera-space polygon ─────────────────
    % Everything is in camera-relative 2D space (right, up).
    % Clicks are recorded via get(ax,'CurrentPoint') near-plane, then
    % projected to camera space. All mesh vertices are projected the same way.
    % inpolygon in that shared 2D space gives exact on-screen selection.
    % ── ROI: PAINT directly on the visible surface, with an Eraser ─────────
    % This uses MATLAB's own patch-picking mechanism (ButtonDownFcn on the
    % surface patch returns the exact 3D point and face you clicked, via
    % event.IntersectionPoint) instead of any custom screen-projection
    % maths. This is the same mechanism MATLAB's own Data Tips use, and
    % it is exact: it always picks the actual visible front-facing
    % triangle under the cursor, with proper depth testing handled
    % internally by the graphics engine — never anything on the far/
    % hidden side of the duct.
    %
    % Workflow:
    %   ● Paint  — click/drag across the surface; every face you pass
    %              over (within a small picking radius) is added to the
    %              selection. This literally paints onto the skin.
    %   ✂ Eraser — same picking, but removes faces from the selection
    %              instead of adding them.
    %   Adjustable brush size lets you paint/erase a wider area per pass.
    function cbROI(app)
        if ~isfield(app.Mesh,'V') || isempty(fieldnames(app.Mesh))
            uialert(app.UIFigure,'Run full analysis first.','No Mesh');
            return;
        end
        m = app.Mesh;
        nv = size(m.V,1);
        nf = size(m.F,1);

        FW = 1180; FH = 900;
        rfig = uifigure('Name','ROI Selection — Surface Tools', ...
            'Color',[1.00 1.00 1.00],'Position',[80 50 FW FH]);

        SPW = 220;   % side panel width
        BH  = 48;    % top status bar height
        AW  = FW - SPW - 12;
        AH  = FH - BH - 12;

        % ── TOP STATUS BAR ───────────────────────────────────────────────
        lblStatus = uilabel(rfig, ...
            'Text','Choose a tool from the panel on the right.', ...
            'Position',[8 FH-BH+8 FW-330 32], ...
            'FontName','Arial','FontSize',12,'FontWeight','bold', ...
            'FontColor',[0.70 0.55 0.05],'BackgroundColor',[1.00 1.00 1.00]);

        btnAnalyse = uibutton(rfig,'push','Text','✔  Analyse ROI', ...
            'Position',[FW-318 FH-BH+8 100 32], ...
            'BackgroundColor',[0.28 0.55 0.88],'FontColor',[1 1 1], ...
            'FontName','Arial','FontWeight','bold','FontSize',10,'Enable','off', ...
            'ButtonPushedFcn',@(~,~)doAnalyse());
        btnClear = uibutton(rfig,'push','Text','Clear All', ...
            'Position',[FW-210 FH-BH+8 100 32], ...
            'BackgroundColor',[0.85 0.86 0.88],'FontColor',[0.12 0.12 0.14], ...
            'FontName','Arial','FontSize',10, ...
            'ButtonPushedFcn',@(~,~)clearAll());
        btnCancel = uibutton(rfig,'push','Text','✕','Position',[FW-100 FH-BH+8 92 32], ...
            'BackgroundColor',[0.50 0.14 0.14],'FontColor',[1 1 1], ...
            'FontName','Arial','FontSize',10, ...
            'ButtonPushedFcn',@(~,~)doCancel());

        % ── 3D AXES (left, main area) ────────────────────────────────────
        ax = uiaxes(rfig,'Position',[8 8 AW AH], ...
            'Color',[1.00 1.00 1.00],'XColor',[0.35 0.35 0.35], ...
            'YColor',[0.35 0.35 0.35],'ZColor',[0.35 0.35 0.35],'GridColor',[0.35 0.35 0.35]);

        % Base surface patch — use REDUCED display mesh for fast interaction.
        % Full mesh (m.F/m.V) is used only for computation, not rendering.
        % Map display vertex roughness: interpolate from full mesh via nearest
        % r_um_disp maps reduced mesh vertex roughness for colormap display.
        hSurf = patch(ax,'Faces',m.Fd,'Vertices',m.Vd, ...
            'FaceColor',[0.55 0.62 0.72],'EdgeColor','none','PickableParts','visible');
        colormap(ax,'jet');
        clim(ax,[0 25]);
        cb = colorbar(ax); cb.Color=[0.35 0.35 0.35];
        cb.Label.String='Roughness (µm)  [0–25]'; cb.Label.Color=[0.35 0.35 0.35];
        axis(ax,'equal','tight'); view(ax,45,30);
        lighting(ax,'flat');
        delete(findall(ax,'Type','light'));
        camlight(ax, 45, 30);    % key light  — front-right-up
        camlight(ax,225, 10);    % fill light — back-left
        camlight(ax,  0,-45);    % rim light  — below
        ax.AmbientLightColor = [0.35 0.35 0.35];  % lifts shadows globally
        xlabel(ax,'X (mm)','Color',[0.35 0.35 0.35]);
        ylabel(ax,'Y (mm)','Color',[0.35 0.35 0.35]);
        zlabel(ax,'Z (mm)','Color',[0.35 0.35 0.35]);

        % Overlay patch for the current selection — drawn on top in a
        % bright highlight colour, so the selection is unambiguous at a
        % glance while the underlying roughness colour stays visible
        % elsewhere on the surface.
        selFaceMask = false(nf,1);   % which FACES are currently selected

        % ── RESTORE previous session's painted selection ──────────────────
        % If the user already painted this specimen in a previous ROI session,
        % restore that selection so they can immediately press Roughest/Smoothest
        % without having to repaint.
        if ~isempty(app.LastROIMask) && numel(app.LastROIMask) == nf
            selFaceMask = app.LastROIMask;
            app.lg(sprintf('Restored previous selection: %d faces painted.', sum(selFaceMask)));
        end
        hSel = patch(ax,'Faces',m.F(selFaceMask,:),'Vertices',m.V, ...
            'FaceColor',[1.00 0.55 0.10],'EdgeColor','none', ...
            'FaceAlpha',0.75,'PickableParts','none');

        % Live preview line for Rectangle/Polygon/Circle — drawn with real
        % 3D points captured via surface picking (event.IntersectionPoint),
        % so the outline always sits exactly on the visible skin, never
        % floating in front of or behind it.
        hold(ax,'on');
        hShapeLine = plot3(ax, NaN, NaN, NaN, '-', ...
            'Color',[1 0.9 0],'LineWidth',2.2);
        hMarkers = gobjects(0);
        % Brush cursor ring — drawn in real 3D mm so its apparent size
        % matches the actual brush radius regardless of zoom level.
        hBrushCursor = plot3(ax, NaN, NaN, NaN, '-', ...
            'Color',[0.08 0.08 0.08],'LineWidth',2.2,'LineStyle','-');
        hold(ax,'off');

        % ── SIDE PANEL (right) ────────────────────────────────────────────
        SX = FW - SPW;
        sp = uipanel(rfig,'Position',[SX 8 SPW AH], ...
            'BackgroundColor',[0.95 0.95 0.96],'BorderType','none');

        uilabel(sp,'Text','TOOL','Position',[10 AH-24 SPW-20 18], ...
            'FontName','Arial','FontSize',10,'FontWeight','bold', ...
            'FontColor',[0.45 0.62 0.88],'BackgroundColor',[0.95 0.95 0.96]);

        % -- 5 tool toggle buttons, single column --
        btnH = 30; btnGap = 6;
        yBtnTop = AH - 50;
        toolDefs = {
            'paint', '●  Paint',          [0.20 0.75 0.45];
            'erase', '✂  Eraser',         [0.80 0.30 0.30];
            'rect',  '▭  Rectangle',      [0.28 0.55 0.88];
            'poly',  '⬠  Polygon',        [0.65 0.45 0.85];
            'circ',  '◯  Circle',         [0.85 0.60 0.20];
        };

        toolBtns = struct();
        for ti = 1:5
            ykey  = toolDefs{ti,1};
            ylab  = toolDefs{ti,2};
            ycol  = toolDefs{ti,3};
            ypos  = yBtnTop - (ti-1)*(btnH+btnGap);
            b = uibutton(sp,'state','Text',ylab,'Value', ti==1, ...
                'Position',[8 ypos SPW-16 btnH], ...
                'BackgroundColor', ternary(ti==1, ycol, [0.85 0.86 0.88]), ...
                'FontColor',[1 1 1],'FontName','Arial','FontWeight','bold','FontSize',11, ...
                'ValueChangedFcn',@(~,~)setTool(ykey));
            toolBtns.(ykey) = b;
            toolColors.(ykey) = ycol;
        end

        % -- Description box (updates per tool) --
        yDesc = yBtnTop - 5*(btnH+btnGap) - 8 - 50;
        pnlDesc = uipanel(sp,'Position',[8 yDesc SPW-16 70], ...
            'BackgroundColor',[0.90 0.91 0.93],'BorderType','none');
        lblDesc = uilabel(pnlDesc,'Text','Click or drag on the surface to add to the selection.', ...
            'Position',[8 6 SPW-32 58],'FontName','Arial','FontSize',9, ...
            'FontColor',[0.30 0.32 0.34],'BackgroundColor',[0.90 0.91 0.93], ...
            'WordWrap','on');

        % -- Brush size slider (used by Paint/Eraser only) --
        yB = yDesc - 14 - 55;
        uilabel(sp,'Text','BRUSH SIZE  (Paint / Eraser)','Position',[10 yB+44 SPW-20 16], ...
            'FontName','Arial','FontSize',9,'FontWeight','bold', ...
            'FontColor',[0.45 0.62 0.88],'BackgroundColor',[0.95 0.95 0.96]);
        lblBrush = uilabel(sp,'Text','Small','Position',[10 yB+24 SPW-20 16], ...
            'FontName','Arial','FontSize',9,'FontColor',[0.30 0.32 0.34], ...
            'BackgroundColor',[0.95 0.95 0.96]);
        sldBrush = uislider(sp,'Limits',[1 5],'Value',2,'MajorTicks',[1 2 3 4 5], ...
            'MajorTickLabels',{'XS','S','M','L','XL'}, ...
            'Position',[12 yB+4 SPW-40 3], ...
            'ValueChangedFcn',@(s,~)setBrush(round(s.Value)));

        % -- Finish-shape button (used by Rectangle/Polygon/Circle) --
        yF = yB - 12 - 28;
        btnFinish = uibutton(sp,'push','Text','✔  Finish Shape','Position',[8 yF SPW-16 28], ...
            'BackgroundColor',[0.28 0.55 0.88],'FontColor',[1 1 1], ...
            'FontName','Arial','FontWeight','bold','FontSize',10,'Enable','off','Visible','off', ...
            'ButtonPushedFcn',@(~,~)finishShape());

        % -- Live stats --
        yS = yF - 8 - 40;
        pnlStats = uipanel(sp,'Position',[8 yS SPW-16 40], ...
            'BackgroundColor',[0.90 0.91 0.93],'BorderType','none');
        lblNSel = uilabel(pnlStats,'Text','0 vertices selected', ...
            'Position',[8 4 SPW-32 30],'FontName','Arial','FontSize',9.5, ...
            'FontColor',[0.30 0.32 0.34],'BackgroundColor',[0.90 0.91 0.93], ...
            'WordWrap','on');

        % ── DONE SELECTION ────────────────────────────────────────────────
        yDone = yS - 8 - 54;
        uipanel(sp,'Position',[8 yDone SPW-16 54], ...
            'BackgroundColor',[0.90 0.91 0.93],'BorderType','none');
        btnDone = uibutton(sp,'push', ...
            'Text','✔  Heatmap of Selection', ...
            'Position',[8 yDone+28 SPW-16 24], ...
            'BackgroundColor',[0.18 0.55 0.28],'FontColor',[1 1 1], ...
            'FontName','Arial','FontWeight','bold','FontSize',10, ...
            'Tooltip','Show roughness heatmap of selected region (0–25 µm)', ...
            'Enable','off', ...
            'ButtonPushedFcn',@(~,~)doneSelection());
        btnShowFull = uibutton(sp,'push', ...
            'Text','↩  Show Full Mesh', ...
            'Position',[8 yDone+2 SPW-16 22], ...
            'BackgroundColor',[0.85 0.86 0.88],'FontColor',[0.12 0.12 0.14], ...
            'FontName','Arial','FontSize',9,'Enable','off', ...
            'ButtonPushedFcn',@(~,~)showFullMesh());

        % ── AUTO ROI section ───────────────────────────────────────────────
        yAuto = yDone - 8 - 264;
        uipanel(sp,'Position',[8 yAuto SPW-16 264], ...
            'BackgroundColor',[0.90 0.91 0.93],'BorderType','none');
        uilabel(sp,'Text','AUTO ROI', ...
            'Position',[10 yAuto+244 SPW-20 16], ...
            'FontName','Arial','FontSize',9,'FontWeight','bold', ...
            'FontColor',[0.45 0.62 0.88],'BackgroundColor',[0.95 0.95 0.96]);

        % Patch radius (0.1 step — editable to 0.5,0.6,0.7,0.8 etc)
        uilabel(sp,'Text','Patch radius (mm):', ...
            'Position',[10 yAuto+220 SPW-20 16], ...
            'FontName','Arial','FontSize',9,'FontColor',[0.30 0.32 0.34], ...
            'BackgroundColor',[0.95 0.95 0.96]);
        spnRadius = uispinner(sp,'Value',2.0,'Limits',[0.1 5.0],'Step',0.1, ...
            'Position',[10 yAuto+198 SPW-36 22], ...
            'FontName','Arial','FontSize',10);

        % N patches spinner
        uilabel(sp,'Text','N patches (for sample modes):', ...
            'Position',[10 yAuto+174 SPW-20 16], ...
            'FontName','Arial','FontSize',9,'FontColor',[0.30 0.32 0.34], ...
            'BackgroundColor',[0.95 0.95 0.96]);
        spnNPatch = uispinner(sp,'Value',5,'Limits',[2 20],'Step',1, ...
            'Position',[10 yAuto+152 SPW-36 22], ...
            'FontName','Arial','FontSize',10);

        % ── Single-patch buttons ─────────────────────────────────────
        uibutton(sp,'push','Text','Roughest Patch', ...
            'Position',[8 yAuto+116 SPW-16 28], ...
            'BackgroundColor',[0.72 0.12 0.08],'FontColor',[1 1 1], ...
            'FontName','Arial','FontWeight','bold','FontSize',11, ...
            'Tooltip','Highest Ra patch within selection — then press Analyse ROI', ...
            'ButtonPushedFcn',@(~,~)autoHighPatch());

        uibutton(sp,'push','Text','Systematic Spatial Sampling', ...
            'Position',[8 yAuto+80 SPW-16 28], ...
            'BackgroundColor',[0.10 0.48 0.38],'FontColor',[1 1 1], ...
            'FontName','Arial','FontWeight','bold','FontSize',9.5, ...
            'Tooltip','N patches via farthest-point sampling — systematic spatial sampling', ...
            'ButtonPushedFcn',@(~,~)autoSamplePatches('even'));

        uibutton(sp,'push','Text','Smoothest Patch', ...
            'Position',[8 yAuto+44 SPW-16 28], ...
            'BackgroundColor',[0.10 0.58 0.80],'FontColor',[1 1 1], ...
            'FontName','Arial','FontWeight','bold','FontSize',11, ...
            'Tooltip','Lowest Ra patch within selection — then press Analyse ROI', ...
            'ButtonPushedFcn',@(~,~)autoLowPatch());

        app.lg('ROI window open. Paint your duct region (avoid cut surfaces), then use AUTO ROI.');
        app.lg('  AUTO ROI buttons work within your painted selection, or on full mesh if nothing painted.');

        % ── shared state ──────────────────────────────────────────────────
        tool        = 'paint';        % 'paint'|'erase'|'rect'|'poly'|'circ'
        brushLevel  = 2;              % 1..5 -> XS..XL
        brushRadii  = [0.15 0.30 0.55 0.90 1.40];  % mm, tuned to typical duct scale
        dragCount   = 0;              % throttle counter — only refresh overlay every N drag calls
        lastCursorP = [];             % last position brush cursor was drawn at (skip tiny moves)
        painting    = false;
        in_verts    = logical([]);
        roiLabel    = 'ROI';    % updated by auto functions before Analyse ROI
        lastPaintPt = [];

        % Shape-drawing state (Rectangle / Polygon / Circle)
        shapePts3   = zeros(0,3);     % surface points clicked so far
        shapeActive = false;          % true while placing points for a shape
        dragStart3  = [];             % first corner / centre, for rect & circle

        % Precompute face centroids once (used for radius-based picking
        % around the exact clicked point, so a single click/drag covers
        % a small neighbourhood of faces, not just the one triangle hit).
        Fc3 = m.V(m.F(:,1),:) + m.V(m.F(:,2),:) + m.V(m.F(:,3),:);
        faceCentroids = Fc3 / 3;
        % Cache face normals once — reused by findBestPatch and patchMask
        % so they are not recomputed on every button press.
        e1_all = m.V(m.F(:,2),:)-m.V(m.F(:,1),:);
        e2_all = m.V(m.F(:,3),:)-m.V(m.F(:,1),:);
        faceNormals = cross(e1_all, e2_all, 2);  % unnormalised, Nf×3

        hSurf.ButtonDownFcn = @onSurfDown;
        rfig.WindowButtonUpFcn = @onUp;
        rfig.WindowButtonMotionFcn = @onDrag;

        setTool('paint');   % initialise status text / colours

        % ── If we restored a previous selection, update the visual state ──
        if any(selFaceMask)
            set(hSel,'Faces', m.F(selFaceMask,:));
            vSel = unique(m.F(selFaceMask,:));
            lblNSel.Text = sprintf('%d vertices selected (restored)', numel(vSel));
            btnAnalyse.Enable = 'on';
            btnDone.Enable    = 'on';
            lblStatus.Text    = 'Previous selection restored. Press Roughest / Smoothest or repaint.';
            lblStatus.FontColor = [0.18 0.55 0.28];
        end
        uiwait(rfig);

        % ── after done ────────────────────────────────────────────────────
        if ~ishandle(rfig); app.lg('ROI cancelled.'); return; end
        % Save the painted selection so it can be restored next session
        app.LastROIMask = selFaceMask;
        close(rfig);
        if isempty(in_verts); app.lg('ROI cancelled.'); return; end

        F    = m.F;
        in_f = in_verts(F(:,1)) & in_verts(F(:,2)) & in_verts(F(:,3));
        nsel = sum(in_verts);
        app.lg(sprintf('ROI: %d / %d vertices (%.1f%%)', ...
            nsel, nv, 100*nsel/nv));

        if sum(in_f) < 4
            app.lg('ROI too small — select a wider area.');
            uialert(app.UIFigure,'Too few triangles selected. Try a wider area.','ROI small');
            return;
        end

        try
            stats       = app.calcMetrics(m, in_verts);
            stats.label = roiLabel;
            app.Stats   = stats;
            app.fillCards(stats);
            app.drawHeat(m, stats, in_f);
            app.drawStat(stats);
            app.drawProf(m, stats);
            app.TabGroup.SelectedTab = app.TabGroup.Children(2);
            app.lg(sprintf('ROI done.  Ra=%.3f  Rq=%.3f  N=%d', ...
                stats.Ra, stats.Rq, nsel));
        catch ME
            app.lg(sprintf('ROI ERROR: %s', ME.message));
        end

        % ════════════════════════════════════════════════════════════════
        %  TOOL SWITCHING
        % ════════════════════════════════════════════════════════════════
        function setTool(t)
            tool = t;
            fn = fieldnames(toolBtns);
            for q = 1:numel(fn)
                key = fn{q};
                if strcmp(key,t)
                    toolBtns.(key).Value = true;
                    toolBtns.(key).BackgroundColor = toolColors.(key);
                else
                    toolBtns.(key).Value = false;
                    toolBtns.(key).BackgroundColor = [0.85 0.86 0.88];
                end
            end

            % Reset any in-progress shape when switching tools
            shapePts3   = zeros(0,3);
            shapeActive = false;
            clearShapePreview();

            % Hide brush cursor when switching to shape tools
            if any(strcmp(t,{'rect','poly','circ'}))
                set(hBrushCursor,'XData',NaN,'YData',NaN,'ZData',NaN);
            end

            isShapeTool = any(strcmp(t,{'rect','poly','circ'}));
            btnFinish.Visible = matlab.lang.OnOffSwitchState(isShapeTool);
            btnFinish.Enable  = 'off';
            sldBrush.Enable   = matlab.lang.OnOffSwitchState(~isShapeTool);

            switch t
                case 'paint'
                    lblStatus.Text = 'PAINT — click or drag on the surface to select.';
                    lblDesc.Text   = 'Click or drag on the surface to add to the selection.';
                case 'erase'
                    lblStatus.Text = 'ERASER — click or drag to remove from the selection.';
                    lblDesc.Text   = 'Click or drag on the surface to remove from the selection.';
                case 'rect'
                    lblStatus.Text = 'RECTANGLE — click one corner, then the opposite corner.';
                    lblDesc.Text   = 'Click two opposite corners directly on the surface to define a rectangular patch.';
                case 'poly'
                    lblStatus.Text = 'POLYGON — click points around the region, then Finish Shape.';
                    lblDesc.Text   = 'Click any number of points on the surface, then press Finish Shape to close the outline.';
                case 'circ'
                    lblStatus.Text = 'CIRCLE — click the centre, then click the edge to set radius.';
                    lblDesc.Text   = 'Click the centre point, then a second point on the surface to set how far the circle should reach.';
            end
            lblStatus.FontColor = [0.70 0.55 0.05];
        end

        function setBrush(lvl)
            brushLevel = lvl;
            names = {'Extra small','Small','Medium','Large','Extra large'};
            lblBrush.Text = names{lvl};
        end

        function clearAll()
            selFaceMask(:) = false;
            shapePts3   = zeros(0,3);
            shapeActive = false;
            clearShapePreview();
            % Remove colored auto-ROI patch overlays
            delete(findobj(ax,'Tag','patchHigh'));
            delete(findobj(ax,'Tag','patchLow'));
            delete(findobj(ax,'Tag','patchSample'));
            delete(findobj(ax,'Tag','heatSel'));
            delete(findobj(ax,'Tag','heatFade'));
            set(hBrushCursor,'XData',NaN,'YData',NaN,'ZData',NaN);
            set(hSurf,'Visible','on');
            set(hSel,'FaceAlpha',0.75);
            refreshSelOverlay(true);
            lblNSel.Text = '0 vertices selected';
            btnAnalyse.Enable  = 'off';
            btnFinish.Enable   = 'off';
            btnDone.Enable     = 'off';
            btnShowFull.Enable = 'off';
        end

        % ════════════════════════════════════════════════════════════════
        %  SURFACE PICKING — shared by every tool. event.IntersectionPoint
        %  comes from MATLAB's own renderer (real depth-tested ray-pick),
        %  so it is always the actual visible point under the cursor —
        %  never the far/hidden wall.
        % ════════════════════════════════════════════════════════════════
        function onSurfDown(~,event)
            p3 = event.IntersectionPoint;
            switch tool
                case {'paint','erase'}
                    painting = true;
                    lastPaintPt = p3;
                    applyBrushAt(p3);
                case 'rect'
                    handleRectClick(p3);
                case 'poly'
                    handlePolyClick(p3);
                case 'circ'
                    handleCircClick(p3);
            end
        end

        function onDrag(~,~)
            % Always update the brush cursor ring so the user can see
            % where the brush is and how big it is, even before clicking.
            if any(strcmp(tool,{'paint','erase'}))
                pt = ax.CurrentPoint;
                if ~isempty(lastPaintPt)
                    p3 = nearestSurfacePoint(pt(1,:));
                else
                    % Before any click, use screen-nearest vertex directly
                    ct  = ax.CameraTarget; cp = ax.CameraPosition; cu = ax.CameraUpVector;
                    fwd = ct-cp; fwd=fwd/norm(fwd);
                    rgt = cross(fwd,cu); rgt=rgt/norm(rgt);
                    upv = cross(rgt,fwd);
                    d   = pt(1,:) - ct;
                    qx  = dot(d,rgt); qy = dot(d,upv);
                    Vc  = m.V - ct;
                    vx  = Vc*rgt'; vy = Vc*upv';
                    [~,idx] = min((vx-qx).^2+(vy-qy).^2);
                    p3 = m.V(idx,:);
                end
                showBrushCursor(p3);
            else
                set(hBrushCursor,'XData',NaN,'YData',NaN,'ZData',NaN);
            end

            if ~painting; return; end
            if ~any(strcmp(tool,{'paint','erase'})); return; end
            pt = ax.CurrentPoint;
            p3 = nearestSurfacePoint(pt(1,:));
            if ~isempty(p3)
                lastPaintPt = p3;
                applyBrushAt(p3);
            end
        end

        function onUp(~,~)
            painting = false;
            dragCount = 0;
            % Full refresh with vertex count on mouse release
            refreshSelOverlay(true);
        end

        % Draw a circle of 36 points in the plane perpendicular to the
        % camera viewing direction, centred at the current surface point,
        % with radius = current brush radius. This gives a ring that lies
        % on the visible surface and clearly shows the brush footprint.
        % Skips re-draw if the cursor has moved less than 10% of brush
        % radius since the last update (avoids excess drawnow calls).
        function showBrushCursor(p3)
            r = brushRadii(brushLevel);
            % Skip if barely moved — cuts drawnow calls on slow machines
            if ~isempty(lastCursorP) && norm(p3 - lastCursorP) < r * 0.1
                return;
            end
            lastCursorP = p3;
            ct  = ax.CameraTarget; cp = ax.CameraPosition; cu = ax.CameraUpVector;
            fwd = ct-cp; fwd=fwd/norm(fwd);
            rgt = cross(fwd,cu); rgt=rgt/norm(rgt);
            upv = cross(rgt,fwd);
            N   = 32;
            th  = linspace(0,2*pi,N+1);
            cx  = p3(1) + r*(cos(th).*rgt(1) + sin(th).*upv(1));
            cy  = p3(2) + r*(cos(th).*rgt(2) + sin(th).*upv(2));
            cz  = p3(3) + r*(cos(th).*rgt(3) + sin(th).*upv(3));
            set(hBrushCursor,'XData',cx,'YData',cy,'ZData',cz);
            drawnow limitrate;
        end

        function p3 = nearestSurfacePoint(queryPt)
            ct  = ax.CameraTarget; cp = ax.CameraPosition; cu = ax.CameraUpVector;
            fwd = ct-cp; fwd=fwd/norm(fwd);
            rgt = cross(fwd,cu); rgt=rgt/norm(rgt);
            upv = cross(rgt,fwd);
            d   = queryPt - ct;
            qx  = dot(d,rgt); qy = dot(d,upv);

            Vc  = m.V - ct;
            vx  = Vc*rgt'; vy = Vc*upv';
            dist2screen = (vx-qx).^2 + (vy-qy).^2;

            [~, sortIdx] = sort(dist2screen);
            poolN = min(12, numel(sortIdx));
            pool  = sortIdx(1:poolN);
            d3 = sum((m.V(pool,:) - lastPaintPt).^2, 2);
            [~, best] = min(d3);
            p3 = m.V(pool(best),:);
        end

        % ════════════════════════════════════════════════════════════════
        %  PAINT / ERASER — brush in real 3D surface distance
        % ════════════════════════════════════════════════════════════════
        function applyBrushAt(p3)
            r = brushRadii(brushLevel);
            d2 = sum((faceCentroids - p3).^2, 2);
            hitFaces = d2 <= r^2;
            if ~any(hitFaces); return; end

            if strcmp(tool,'paint')
                selFaceMask(hitFaces) = true;
            else
                selFaceMask(hitFaces) = false;
            end
            % Throttle: only redraw the selection overlay every 6 drag
            % calls. On a 490k-triangle mesh, set(hSel,'Faces',...) on
            % every mouse pixel is the single biggest source of lag.
            dragCount = dragCount + 1;
            if dragCount >= 6
                dragCount = 0;
                refreshSelOverlay(false);  % skip vertex count during drag
            end
        end

        % ════════════════════════════════════════════════════════════════
        %  RECTANGLE — two surface clicks define opposite corners. The
        %  rectangle is built directly in 3D using the camera's right/up
        %  basis at the moment of the first click, then every mesh face
        %  whose centroid falls within that 3D quad (projected onto the
        %  same right/up plane) is selected. Because both corners are
        %  real picked surface points, the rectangle always lies flush
        %  against the surface rather than floating in screen space.
        % ════════════════════════════════════════════════════════════════
        function handleRectClick(p3)
            if isempty(dragStart3)
                dragStart3 = p3;
                shapePts3 = p3;
                shapeActive = true;
                lblStatus.Text = 'RECTANGLE — now click the opposite corner.';
                drawShapeMarkers();
            else
                applyRectSelection(dragStart3, p3);
                dragStart3 = [];
                shapePts3 = zeros(0,3);
                shapeActive = false;
                clearShapePreview();
                lblStatus.Text = 'Rectangle applied. Click again for another, or Analyse ROI.';
            end
        end

        function applyRectSelection(c1, c2)
            [rgt,upv] = camBasis();
            centre = (c1+c2)/2;
            d  = faceCentroids - centre;
            fx = d*rgt'; fy = d*upv';
            half = (c2-c1);
            hx = abs(dot(half,rgt))/2; hy = abs(dot(half,upv))/2;
            hx = max(hx, 1e-6); hy = max(hy, 1e-6);
            hit = abs(fx) <= hx & abs(fy) <= hy;
            % Restrict to faces reasonably close in depth to the two
            % clicked points, so the rectangle does not reach through to
            % the opposite duct wall.
            fwdv = cross(rgt,upv);
            dz   = d*fwdv';
            depthRef = mean([dot(c1-centre,fwdv), dot(c2-centre,fwdv)]);
            depthTol = max(abs(dot(c2-c1,fwdv)), 0.3);
            hit = hit & abs(dz-depthRef) <= depthTol;
            if strcmp(tool,'rect')
                selFaceMask(hit) = true;
            end
            refreshSelOverlay(true);
        end

        % ════════════════════════════════════════════════════════════════
        %  POLYGON — click any number of surface points, Finish Shape to
        %  close it. Faces are selected if their centroid, projected onto
        %  the camera right/up plane at the time of finishing, falls
        %  inside the 2D polygon AND is within depth tolerance of the
        %  clicked points (same anti-tunnelling guard as Rectangle).
        % ════════════════════════════════════════════════════════════════
        function handlePolyClick(p3)
            shapePts3(end+1,:) = p3;
            shapeActive = true;
            drawShapeMarkers();
            drawShapeOutline();
            btnFinish.Enable = matlab.lang.OnOffSwitchState(size(shapePts3,1) >= 3);
            lblStatus.Text = sprintf('Polygon: %d point(s) placed. Click more or press Finish Shape.', ...
                size(shapePts3,1));
        end

        function finishShape()
            if strcmp(tool,'poly') && size(shapePts3,1) >= 3
                applyPolySelection(shapePts3);
            end
            shapePts3 = zeros(0,3);
            shapeActive = false;
            clearShapePreview();
            btnFinish.Enable = 'off';
            lblStatus.Text = 'Polygon applied. Click again for another, or Analyse ROI.';
        end

        function applyPolySelection(pts3)
            [rgt,upv] = camBasis();
            fwdv = cross(rgt,upv);
            centre = mean(pts3,1);
            d2d = pts3 - centre;
            px = d2d*rgt'; py = d2d*upv';

            dF = faceCentroids - centre;
            fx = dF*rgt'; fy = dF*upv'; fz = dF*fwdv';
            inPoly = inpolygon(fx, fy, px, py);

            ptsDepth = (pts3-centre)*fwdv';
            depthRef = mean(ptsDepth);
            depthTol = max(max(ptsDepth)-min(ptsDepth), 0.3);
            inDepth = abs(fz-depthRef) <= depthTol;

            hit = inPoly & inDepth;
            selFaceMask(hit) = true;
            refreshSelOverlay(true);
        end

        % ════════════════════════════════════════════════════════════════
        %  CIRCLE — first click = centre, second click = a point on the
        %  desired edge (sets the radius in real 3D distance from centre,
        %  not screen pixels, so it is consistent regardless of zoom).
        % ════════════════════════════════════════════════════════════════
        function handleCircClick(p3)
            if isempty(dragStart3)
                dragStart3 = p3;
                shapePts3 = p3;
                shapeActive = true;
                lblStatus.Text = 'CIRCLE — now click a point on the desired edge.';
                drawShapeMarkers();
            else
                applyCircSelection(dragStart3, p3);
                dragStart3 = [];
                shapePts3 = zeros(0,3);
                shapeActive = false;
                clearShapePreview();
                lblStatus.Text = 'Circle applied. Click again for another, or Analyse ROI.';
            end
        end

        function applyCircSelection(centre3, edge3)
            r = norm(edge3-centre3);
            if r < 1e-6; return; end
            d2 = sum((faceCentroids - centre3).^2, 2);
            hit = d2 <= r^2;
            selFaceMask(hit) = true;
            refreshSelOverlay(true);
        end

        % ── camera right/up basis, shared by rect/poly/circ math ─────────
        function [rgt,upv] = camBasis()
            ct  = ax.CameraTarget; cp = ax.CameraPosition; cu = ax.CameraUpVector;
            fwd = ct-cp; fwd = fwd/norm(fwd);
            rgt = cross(fwd,cu); rgt = rgt/norm(rgt);
            upv = cross(rgt,fwd);
        end

        % ── live preview drawing for rect/poly/circ ──────────────────────
        function drawShapeMarkers()
            hold(ax,'on');
            hm = plot3(ax, shapePts3(end,1), shapePts3(end,2), shapePts3(end,3), ...
                'o','Color',[1 0.9 0],'MarkerFaceColor',[1 0.9 0], ...
                'MarkerSize',10,'LineWidth',1.5);
            hMarkers(end+1) = hm;
            hold(ax,'off');
        end

        function drawShapeOutline()
            if size(shapePts3,1) > 1
                xs = [shapePts3(:,1); shapePts3(1,1)];
                ys = [shapePts3(:,2); shapePts3(1,2)];
                zs = [shapePts3(:,3); shapePts3(1,3)];
                set(hShapeLine,'XData',xs,'YData',ys,'ZData',zs);
            end
        end

        function clearShapePreview()
            for hh = hMarkers
                if ishandle(hh); delete(hh); end
            end
            hMarkers = gobjects(0);
            set(hShapeLine,'XData',NaN,'YData',NaN,'ZData',NaN);
        end

        function refreshSelOverlay(fullUpdate)
            if nargin < 1; fullUpdate = true; end
            set(hSel,'Faces', m.F(selFaceMask,:));
            % Enable Done Selection when any faces are painted
            hasSelection = any(selFaceMask);
            btnDone.Enable = matlab.lang.OnOffSwitchState(hasSelection);
            if fullUpdate
                % unique() on a large face list is expensive — only run
                % this on mouse-up or after shape tools, not mid-drag.
                vSel = unique(m.F(selFaceMask,:));
                lblNSel.Text = sprintf('%d vertices selected', numel(vSel));
                btnAnalyse.Enable = matlab.lang.OnOffSwitchState(~isempty(vSel));
            else
                % During drag: show face count instead (cheap)
                nf = sum(selFaceMask);
                lblNSel.Text = sprintf('~%d faces selected…', nf);
                btnAnalyse.Enable = matlab.lang.OnOffSwitchState(nf > 0);
            end
            drawnow limitrate;
        end

        % ════════════════════════════════════════════════════════════════
        %  FINAL ACTIONS
        % ════════════════════════════════════════════════════════════════
        % ── AUTO ROI FUNCTIONS ─────────────────────────────────────────────
        % All three modes operate WITHIN selFaceMask when any faces are
        % painted, or across the full mesh if nothing is painted yet.
        % Orange manual selection stays visible — auto patches are drawn
        % ON TOP as separate colored patch objects.

        % ── FAST PATCH SEARCH ────────────────────────────────────────────
        % Subsamples the candidate pool to ~600 points so runtime is
        % always fast regardless of mesh size. validMask restricts both
        % the candidate pool and the neighbourhood evaluation.
        function [bestPt, bestMu] = findBestPatch(r, wantMax, validMask)
            faceR = (m.r_um(m.F(:,1))+m.r_um(m.F(:,2))+m.r_um(m.F(:,3)))/3;
            fc = faceCentroids(validMask,:);
            fr = faceR(validMask);
            nfc  = size(fc,1);
            if nfc == 0; bestPt = [0 0 0]; bestMu = NaN; return; end
            step = max(1, floor(nfc/600));
            cand = fc(1:step:end,:);
            nC   = size(cand,1);
            mu   = NaN(nC,1);
            r2   = r^2;
            % Use cached faceNormals (computed once when ROI window opened)
            fnSub = faceNormals(validMask,:);  % normals for valid faces only
            for ci = 1:nC
                dx = fc(:,1)-cand(ci,1);
                dy = fc(:,2)-cand(ci,2);
                dz = fc(:,3)-cand(ci,3);
                d2 = dx.*dx+dy.*dy+dz.*dz;
                in3D = d2 <= r2;
                if ~any(in3D); continue; end
                tight = d2 <= (r/3)^2;
                if ~any(tight); tight = in3D; end
                nrm = mean(fnSub(tight,:),1);
                nlen = norm(nrm);
                if nlen < 1e-12
                    inR = in3D;
                else
                    nrm = nrm/nlen;
                    d   = [dx dy dz];
                    dt  = d - (d*nrm').*nrm;
                    inR = in3D & (sum(dt.*dt,2) <= r2);
                end
                if any(inR); mu(ci) = mean(fr(inR)); end
            end
            if wantMax; [bestMu,bi] = max(mu); else; [bestMu,bi] = min(mu); end
            bestPt = cand(bi,:);
        end

        % ── PATCH MASK — circular disc on local tangent plane ───────────
        % Selects faces within radius r of cPt in the LOCAL tangent plane.
        % Two-step filter prevents selecting opposite duct wall faces:
        % 1. Hard 3D distance limit: face must be within r in 3D
        % 2. Tangent-plane disc: face must project within r in the plane
        % Both conditions must be true — the 3D limit handles the case
        % where opposite-wall faces project close to the centre in 2D
        % but are physically far away through the duct lumen.
        function mask = patchMask(cPt, r)
            dx = faceCentroids(:,1)-cPt(1);
            dy = faceCentroids(:,2)-cPt(2);
            dz = faceCentroids(:,3)-cPt(3);
            d2 = dx.*dx+dy.*dy+dz.*dz;
            r2 = r^2;
            % Hard 3D distance gate — eliminates opposite wall immediately
            in3D = d2 <= r2;
            if ~any(in3D); mask = in3D; return; end
            tight = d2 <= (r/3)^2;
            if ~any(tight); tight = in3D; end
            nrm = mean(faceNormals(tight,:),1);  % use cached normals
            nlen = norm(nrm);
            if nlen < 1e-12
                % Degenerate normal — fall back to pure 3D sphere
                mask = in3D;
                return;
            end
            nrm = nrm / nlen;
            % Project the 3D-filtered faces onto the tangent plane
            d   = [dx dy dz];
            dt  = d - (d*nrm').*nrm;   % tangent component only
            r2t = sum(dt.*dt,2);
            % Must satisfy BOTH: within r in 3D AND within r in tangent plane
            mask = in3D & (r2t <= r2);
        end

        % ── GET WORKING REGION ───────────────────────────────────────────
        % Returns the set of faces to search within. If the user has
        % painted a selection, use that. Otherwise use the full mesh.
        function workMask = getWorkMask()
            if any(selFaceMask)
                workMask = selFaceMask;
                app.lg('  Working within painted selection.');
            else
                workMask = true(size(selFaceMask));
                app.lg('  No selection — working on full mesh.');
            end
        end

        % ── DRAW COLORED PATCH ───────────────────────────────────────────
        % Draws a colored patch object on the axes WITHOUT hiding the
        % orange selFaceMask overlay — both are visible simultaneously.
        function drawColorPatch(mask, tag, col)
            delete(findobj(ax,'Tag',tag));
            if ~any(mask); return; end
            hold(ax,'on');
            patch(ax,'Faces',m.F(mask,:),'Vertices',m.V, ...
                'FaceColor',col,'EdgeColor','none','FaceAlpha',0.88,'Tag',tag, ...
                'PickableParts','none');  % don't intercept brush clicks
            hold(ax,'off');
        end

        % ROUGHEST PATCH (RED) — within painted selection
        function autoHighPatch()
            r = spnRadius.Value;
            t0 = tic;
            work = getWorkMask();
            app.lg(sprintf('Roughest Patch — radius %.1f mm, %d candidate faces ...', ...
                r, sum(work)));
            [cPt, maxMu] = findBestPatch(r, true, work);
            if isnan(maxMu)
                app.lg('  No faces found in radius — try a larger radius.');
                lblStatus.Text = 'No faces in radius. Increase patch radius.';
                lblStatus.FontColor = [0.8 0.3 0];
                return;
            end
            mask = patchMask(cPt, r) & work;
            delete(findobj(ax,'Tag','patchLow'));
            delete(findobj(ax,'Tag','patchSample'));
            drawColorPatch(mask, 'patchHigh', [0.92 0.08 0.06]);
            selFaceMask(:) = false;
            selFaceMask(mask) = true;
            refreshSelOverlay(true);
            app.lg(sprintf('  Done %.1fs | centre [%.2f %.2f %.2f] | Ra~%.3f um | %d faces', ...
                toc(t0), cPt, maxMu, sum(mask)));
            roiLabel = 'ROI Roughest';
            lblStatus.Text = sprintf('Roughest — Ra~%.3f um  |  press Analyse ROI', maxMu);
            lblStatus.FontColor = [0.80 0.10 0.08];
        end

        % SMOOTHEST PATCH (SKY BLUE) — within painted selection
        function autoLowPatch()
            r = spnRadius.Value;
            t0 = tic;
            work = getWorkMask();
            app.lg(sprintf('Smoothest Patch — radius %.1f mm, %d candidate faces ...', ...
                r, sum(work)));
            [cPt, minMu] = findBestPatch(r, false, work);
            if isnan(minMu)
                app.lg('  No faces found in radius — try a larger radius.');
                lblStatus.Text = 'No faces in radius. Increase patch radius.';
                lblStatus.FontColor = [0.8 0.3 0];
                return;
            end
            mask = patchMask(cPt, r) & work;
            delete(findobj(ax,'Tag','patchHigh'));
            delete(findobj(ax,'Tag','patchSample'));
            drawColorPatch(mask, 'patchLow', [0.40 0.78 0.95]);
            selFaceMask(:) = false;
            selFaceMask(mask) = true;
            refreshSelOverlay(true);
            app.lg(sprintf('  Done %.1fs | centre [%.2f %.2f %.2f] | Ra~%.3f um | %d faces', ...
                toc(t0), cPt, minMu, sum(mask)));
            roiLabel = 'ROI Smoothest';
            lblStatus.Text = sprintf('Smoothest — Ra~%.3f um  |  press Analyse ROI', minMu);
            lblStatus.FontColor = [0.08 0.50 0.75];
        end

        % SAMPLE PATCHES — mode: 'rough'|'smooth'|'even'|'random'
        % rough  → N non-overlapping highest-Ra patches (dark red)
        % smooth → N non-overlapping lowest-Ra patches  (dark blue)
        % even   → N farthest-point spread patches      (teal)
        % random → N randomly placed patches            (purple)
        % All use the same patch radius and work within painted selection.
        function autoSamplePatches(mode)
            if nargin < 1; mode = 'even'; end
            r  = spnRadius.Value;
            N  = round(spnNPatch.Value);
            t0 = tic;
            work = getWorkMask();
            app.lg(sprintf('Sample Patches [%s] x%d — radius %.2f mm, %d faces ...', ...
                mode, N, r, sum(work)));
            faceR = (m.r_um(m.F(:,1))+m.r_um(m.F(:,2))+m.r_um(m.F(:,3)))/3;
            fc    = faceCentroids(work,:);
            fr    = faceR(work);
            nfc   = size(fc,1);
            if nfc < 1
                lblStatus.Text = 'Nothing selected.'; return;
            end

            if strcmp(mode,'even') || strcmp(mode,'random')
                % Seed placement: farthest-point (even) or random
                step = max(1, floor(nfc/2000));
                sub  = fc(1:step:end,:);
                if strcmp(mode,'random')
                    rng('shuffle');
                    idx = randperm(size(sub,1), min(N,size(sub,1)));
                    seedPts = sub(idx,:);
                    N = size(seedPts,1);
                else
                    [~,s1] = min(sum((sub-mean(sub)).^2,2));
                    seeds  = zeros(N,1); seeds(1) = s1;
                    minD   = sum((sub-sub(s1,:)).^2,2);
                    for k = 2:N
                        [~,seeds(k)] = max(minD);
                        minD = min(minD, sum((sub-sub(seeds(k),:)).^2,2));
                    end
                    seedPts = sub(seeds,:);
                end
                col = [0.10 0.48 0.38];   % teal
                if strcmp(mode,'random'); col = [0.40 0.38 0.65]; end  % purple
                pTag = 'patchSample';

            else
                % rough / smooth: greedily pick N non-overlapping best patches
                % Score every candidate, pick best, mark as used, repeat.
                step = max(1, floor(nfc/600));
                cand = fc(1:step:end,:);
                nC   = size(cand,1);
                mu   = NaN(nC,1);
                r2   = r^2;
                % Use cached faceNormals
                fnWork = faceNormals(work,:);
                for ci = 1:nC
                    dx = fc(:,1)-cand(ci,1); dy=fc(:,2)-cand(ci,2); dz=fc(:,3)-cand(ci,3);
                    d2 = dx.*dx+dy.*dy+dz.*dz;
                    in3D = d2 <= r2;
                    if ~any(in3D); continue; end
                    tight = d2 <= (r/3)^2; if ~any(tight); tight=in3D; end
                    nrm = mean(fnWork(tight,:),1); nl=norm(nrm);
                    if nl<1e-12; inR=in3D;
                    else; nrm=nrm/nl; d=[dx dy dz]; dt=d-(d*nrm').*nrm;
                        inR = in3D & (sum(dt.*dt,2)<=r2);
                    end
                    if any(inR); mu(ci)=mean(fr(inR)); end
                end
                available = true(nC,1);
                seedPts   = zeros(N,3);
                nFound    = 0;
                for k = 1:N
                    mu_avail = mu; mu_avail(~available) = NaN;
                    if strcmp(mode,'rough')
                        [~,bi] = max(mu_avail);
                    else
                        [~,bi] = min(mu_avail);
                    end
                    if isnan(mu(bi)); break; end
                    seedPts(nFound+1,:) = cand(bi,:);
                    nFound = nFound+1;
                    % Mark all candidates within 2r as unavailable (no overlap)
                    dx=cand(:,1)-cand(bi,1); dy=cand(:,2)-cand(bi,2); dz=cand(:,3)-cand(bi,3);
                    available(dx.*dx+dy.*dy+dz.*dz <= (2*r)^2) = false;
                end
                seedPts = seedPts(1:nFound,:);
                N = nFound;
                col = [0.65 0.10 0.05];   % dark red for rough
                if strcmp(mode,'smooth'); col = [0.05 0.32 0.65]; end  % dark blue
                pTag = 'patchSample';
            end

            % Build mask and compute Ra per patch
            allMask = false(size(selFaceMask));
            patchRa = zeros(N,1);
            for k = 1:N
                localMask = patchMask(seedPts(k,:), r) & work;
                allMask = allMask | localMask;
                pf = m.F(localMask,:);
                if isempty(pf); continue; end
                e1 = m.V(pf(:,2),:)-m.V(pf(:,1),:);
                e2 = m.V(pf(:,3),:)-m.V(pf(:,1),:);
                fa = 0.5*sqrt(sum(cross(e1,e2).^2,2));
                rv = (m.r_um(pf(:,1))+m.r_um(pf(:,2))+m.r_um(pf(:,3)))/3;
                patchRa(k) = sum(fa.*rv)/max(sum(fa),1e-12);
            end
            % Clear other auto patches — mutual exclusion
            delete(findobj(ax,'Tag','patchHigh'));
            delete(findobj(ax,'Tag','patchLow'));
            selFaceMask(:) = work;
            refreshSelOverlay(false);
            drawColorPatch(allMask, pTag, col);
            muRa=mean(patchRa); sdRa=std(patchRa); cv=100*sdRa/max(muRa,1e-12);
            app.lg(sprintf('  Done %.1fs [%s] | Ra: %.3f+/-%.3f um (CV=%.1f%%)', ...
                toc(t0), mode, muRa, sdRa, cv));
            for k = 1:N
                app.lg(sprintf('    Patch %2d: %.3f um', k, patchRa(k)));
            end
            roiLabel = sprintf('Systematic Spatial Sampling N=%d', N);
            lblStatus.Text = sprintf('[%s] %d patches Ra=%.3f+/-%.3f um CV=%.1f%%', ...
                mode, N, muRa, sdRa, cv);
            lblStatus.FontColor = col;
        end

        % Backwards compat — brown button calls red button
        function autoRoughestPatch(); autoHighPatch(); end

        % ── DONE SELECTION → HEATMAP ─────────────────────────────────────
        % Hides the full-mesh surface and shows only the selected region
        % coloured by roughness (jet, 0–25 µm). The orange hSel overlay
        % is hidden so the heatmap colours are unobstructed.
        % Auto ROI buttons continue working within this cropped view.
        function doneSelection()
            if ~any(selFaceMask)
                lblStatus.Text = 'Nothing selected yet.';
                return;
            end
            % Keep full mesh visible but fade unselected faces to light grey
            % transparent — lets you see what you missed while focusing on
            % the selected region. Selected faces show roughness heatmap.
            delete(findobj(ax,'Tag','heatSel'));
            delete(findobj(ax,'Tag','heatFade'));
            set(hSel,'FaceAlpha',0);   % hide orange, replaced by heatmap below
            hold(ax,'on');
            % 1. Faded grey for unselected faces (semi-transparent so
            %    you can still see the anatomy behind your selection)
            notSel = ~selFaceMask;
            if any(notSel)
                patch(ax,'Faces',m.F(notSel,:),'Vertices',m.V, ...
                    'FaceColor',[0.75 0.75 0.75],'EdgeColor','none', ...
                    'FaceAlpha',0.18,'Tag','heatFade', ...
                    'PickableParts','visible');
            end
            % 2. Heatmap on selected faces — jet 0-25 µm, fully opaque
            hHeat = patch(ax,'Faces',m.F(selFaceMask,:),'Vertices',m.V, ...
                'FaceVertexCData',m.r_um, ...
                'FaceColor','interp','EdgeColor','none','FaceAlpha',1.0, ...
                'PickableParts','visible','Tag','heatSel');
            hold(ax,'off');
            colormap(ax,'jet'); clim(ax,[0 25]);
            cb = colorbar(ax);
            cb.Color = [0.35 0.35 0.35];
            cb.Label.String = 'Roughness (µm)  [0–25]';
            cb.Label.Color  = [0.35 0.35 0.35];
            lighting(ax,'flat');
        delete(findall(ax,'Type','light'));
        camlight(ax, 45, 30);    % key light  — front-right-up
        camlight(ax,225, 10);    % fill light — back-left
        camlight(ax,  0,-45);    % rim light  — below
        ax.AmbientLightColor = [0.35 0.35 0.35];  % lifts shadows globally
            % Re-attach picking to both patches
            hHeat.ButtonDownFcn = @onSurfDown;
            hFade = findobj(ax,'Tag','heatFade');
            if ~isempty(hFade); hFade.ButtonDownFcn = @onSurfDown; end
            set(hSurf,'Visible','on');
            btnShowFull.Enable = 'on';
            btnDone.Enable     = 'off';
            lblStatus.Text = 'Selected region: heatmap. Unselected: faded. Use AUTO ROI below.';
            lblStatus.FontColor = [0.18 0.55 0.28];
            app.lg('Done Selection: heatmap on selection, faded grey on rest.');
        end

        % ── SHOW FULL MESH ────────────────────────────────────────────────
        % Restores the full-mesh surface and hides the cropped heatmap.
        function showFullMesh()
            delete(findobj(ax,'Tag','heatSel'));
            delete(findobj(ax,'Tag','heatFade'));
            set(hSurf,'Visible','on');
            set(hSel,'FaceAlpha',0.75);
            btnShowFull.Enable = 'off';
            if any(selFaceMask)
                btnDone.Enable = 'on';
            end
            lblStatus.Text = 'Full mesh restored. Paint more or press Done Selection again.';
            lblStatus.FontColor = [0.38 0.40 0.44];
        end

        function doAnalyse()
            vSel = unique(m.F(selFaceMask,:));
            if isempty(vSel)
                lblStatus.Text = 'Nothing selected yet.';
                lblStatus.FontColor = [1 0.6 0.2];
                return;
            end
            in_verts = false(nv,1);
            in_verts(vSel) = true;
            app.lg(sprintf('ROI confirmed: %d verts, %d faces.', ...
                numel(vSel), sum(selFaceMask)));
            uiresume(rfig);
        end

        function doCancel()
            in_verts = logical([]);
            uiresume(rfig);
        end

    end % cbROI

    function cbCSV(app)
        if ~isfield(app.Stats,'Ra')
            uialert(app.UIFigure,'Run analysis first.','No Results'); return;
        end
        od = app.EdiOut.Value;
        if ~exist(od,'dir'); mkdir(od); end
        s = app.Stats;
        T = table({s.label}', s.Ra, s.Rq, s.Rmax, s.Rt, s.Rp, s.Rv, ...
            s.Rsk, s.Rku, s.SV, s.R, s.Ao, s.As, s.Vol, s.nv, ...
            'VariableNames',{'Label','Ra_um','Rq_um','Rmax_um','Rt_um', ...
            'Rp_um','Rv_um','Rsk','Rku','SV_mm1','R_index', ...
            'Area_orig_mm2','Area_smooth_mm2','Vol_mm3','Voxels'});
        fout = fullfile(od,'roughness.csv');
        writetable(T,fout);
        app.lg(sprintf('CSV saved: %s',fout));
        uialert(app.UIFigure,fout,'Saved','Icon','success');
    end

    % ======================================================================
    %  ANALYSIS  — sparse Laplacian, no vertex loops
    % ======================================================================
    function mesh = runAnalysis(app, fpath)
        seg  = app.SpinSeg.Value;
        vox  = str2double(app.EdiVox.Value);
        nit  = app.SpinSmooth.Value;
        if isnan(vox)||vox<=0; vox=0.018; end

        tAll = tic;
        t0 = tic;
        app.lg('  Reading NRRD...');
        [vol,meta] = nrrd_read(fpath);
        if isfield(meta,'sp') && numel(meta.sp)>=3 && all(meta.sp>0)
            vs = abs(meta.sp(:)');
        else
            vs = repmat(vox,1,3);
        end
        app.lg(sprintf('  Voxel: %.4f x %.4f x %.4f mm  (%.1fs)', vs(1),vs(2),vs(3),toc(t0)));

        t0 = tic;
        app.lg('  Pre-processing mask...');
        mask = (vol == seg);
        clear vol;                              % free raw volume — no longer needed
        if sum(mask(:))==0
            error('Label %d not found.', seg);
        end
        app.lg(sprintf('    fill3d... (%d voxels before)', sum(mask(:))));
        tA = tic;
        mask = fill3d(mask, 5000);
        app.lg(sprintf('    fill3d done (%.1fs)', toc(tA)));

        tA = tic;
        CC   = bwconncomp(mask,26);
        app.lg(sprintf('    bwconncomp done, %d components (%.1fs)', CC.NumObjects, toc(tA)));

        np   = cellfun(@numel,CC.PixelIdxList);
        [~,ix] = max(np);
        m2   = false(size(mask));
        m2(CC.PixelIdxList{ix}) = true;
        clear CC np ix;                         % free component list

        tA = tic;
        % Skip imopen on large volumes (>2M voxels) — bwconncomp already
        % handles isolated noise; imopen adds 3-5s for negligible gain.
        if sum(m2(:)) < 2e6
            mask = imopen(m2, strel('cuboid',[3 3 3]));
        else
            mask = m2;
        end
        clear m2;
        app.lg(sprintf('    mask clean done (%.1fs)', toc(tA)));
        app.lg(sprintf('  Voxels: %d  (mask stage %.1fs)', sum(mask(:)), toc(t0)));

        % ── Heightmaps built NOW while mask is still alive ─────────────────
        % Must be done before clearing mask below.
        t0 = tic;
        app.lg('  Building heightmaps...');
        [sx,sy,sz] = size(mask);

        [~, hmXY] = max(mask, [], 3);
        hmXY(~any(mask,3)) = NaN;
        hmXY = single(hmXY);                   % single = 4x smaller than double

        maskXZ = permute(mask, [2 1 3]);
        [~, hmXZ] = max(maskXZ, [], 1);
        hmXZ = reshape(hmXZ, sx, sz);
        hasXZ = squeeze(any(maskXZ,1));
        hmXZ(~hasXZ) = NaN;
        hmXZ = single(hmXZ);
        clear maskXZ hasXZ;

        [~, hmYZ] = max(mask, [], 1);
        hmYZ = reshape(hmYZ, sy, sz);
        hasYZ = squeeze(any(mask,1));
        hmYZ(~hasYZ) = NaN;
        hmYZ = single(hmYZ);
        clear hasYZ;

        hmXY(hmXY<=1) = NaN; hmXZ(hmXZ<=1) = NaN; hmYZ(hmYZ<=1) = NaN;
        app.lg(sprintf('  Heightmaps done (%.1fs)', toc(t0)));

        % ── Build mesh ─────────────────────────────────────────────────────
        t0 = tic;
        app.lg('  Building mesh...');
        tA = tic;
        % single() halves smooth3 RAM: 53 MB vs 107 MB for 13M-voxel vol
        ms = smooth3(single(mask),'gaussian',3,0.8);
        nvox_saved = sum(mask(:));  % save before clearing
        clear mask;                             % free mask — no longer needed
        app.lg(sprintf('    smooth3 done (%.1fs)', toc(tA)));
        tA = tic;
        [F,Vr] = isosurface(ms,0.5);  % ms is single; isosurface accepts single
        clear ms;                               % free smoothed volume immediately
        app.lg(sprintf('    isosurface done (%.1fs)', toc(tA)));

        % Scale to physical units; store as double for metric accuracy
        V        = [Vr(:,1)*vs(1), Vr(:,2)*vs(2), Vr(:,3)*vs(3)];
        nv       = size(V,1);
        app.lg(sprintf('  Mesh: %d verts, %d tri  (%.1fs)', nv, size(F,1), toc(t0)));

        % ── Reduced display mesh (max 80k faces) ───────────────────────────
        tA = tic;
        MAX_DISPLAY_FACES = 80000;
        if size(F,1) > MAX_DISPLAY_FACES
            ratio = MAX_DISPLAY_FACES / size(F,1);
            [Fd,Vd_r] = reducepatch(F, Vr, ratio);
            Vd = [Vd_r(:,1)*vs(1), Vd_r(:,2)*vs(2), Vd_r(:,3)*vs(3)];
            clear Vd_r;
            app.lg(sprintf('  Display mesh: %d tri (%.1fs)', size(Fd,1), toc(tA)));
        else
            Fd = F; Vd = V;
        end
        clear Vr;                               % free raw voxel vertices

        % ── Sparse Laplacian smoothing ──────────────────────────────────────
        t0 = tic;
        app.lg(sprintf('  Laplacian smoothing %d iter...', nit));
        ii = [F(:,1);F(:,1);F(:,2);F(:,2);F(:,3);F(:,3)];
        jj = [F(:,2);F(:,3);F(:,1);F(:,3);F(:,1);F(:,2)];
        A  = sparse(ii,jj,1,nv,nv);
        clear ii jj;                            % free ~23 MB right away
        dg = full(sum(A,2)); dg(dg==0) = 1;
        L  = spdiags(1./dg,0,nv,nv) * A;
        clear A dg;                             % free adjacency matrix
        Vs = single(V);    % single precision: halves Vs RAM (~5MB vs 11MB)
        for it = 1:nit
            Vs = single(L * double(Vs));  % L stays sparse double; Vs cycles through single
        end
        clear L;
        Vs = double(Vs);   % back to double for accurate metric computation
        app.lg(sprintf('  Laplacian done (%.1fs)', toc(t0)));

        r_um = single(sqrt(sum((V-Vs).^2,2)) * 1000);   % single: 2 MB not 4 MB
        app.lg(sprintf('  TOTAL analysis time: %.1fs', toc(tAll)));

        mesh.F    = F;
        mesh.V    = V;
        mesh.Vs   = Vs;
        mesh.r_um = r_um;
        mesh.vs   = vs;
        mesh.nvox = nvox_saved;
        mesh.hmXY = hmXY;
        mesh.hmXZ = hmXZ;
        mesh.hmYZ = hmYZ;
        mesh.Fd   = Fd;   % reduced display mesh faces (may == F if small)
        mesh.Vd   = Vd;   % reduced display mesh vertices
    end

    % ======================================================================
    %  METRICS — works on any logical vertex selection
    % ======================================================================
    function s = calcMetrics(app, mesh, in_v)
        V   = mesh.V;  Vs = mesh.Vs;
        F   = mesh.F;  r  = mesh.r_um;
        nv  = size(V,1);
        in  = logical(in_v(:));

        if numel(in) ~= nv
            error('in_v length %d != vertex count %d', numel(in), nv);
        end

        % Face mask: ALL 3 vertices must be selected
        in_f = in(F(:,1)) & in(F(:,2)) & in(F(:,3));
        Fr   = F(in_f,:);

        if size(Fr,1) < 4
            error('No complete triangles in selection. Use a wider ROI.');
        end

        rv  = r(in);          % roughness of selected vertices

        % Face geometry
        e1  = V(Fr(:,2),:)-V(Fr(:,1),:);
        e2  = V(Fr(:,3),:)-V(Fr(:,1),:);
        cx  = cross(e1,e2,2);
        fa  = 0.5*sqrt(sum(cx.^2,2));         % original face areas

        e1s = Vs(Fr(:,2),:)-Vs(Fr(:,1),:);
        e2s = Vs(Fr(:,3),:)-Vs(Fr(:,1),:);
        fas = 0.5*sqrt(sum(cross(e1s,e2s,2).^2,2)); % smooth face areas

        Ao  = sum(fa);
        As  = sum(fas);
        Vol = abs(sum(dot(V(Fr(:,1),:),cx,2)/6));

        % Area-weighted roughness
        rf  = (r(Fr(:,1))+r(Fr(:,2))+r(Fr(:,3)))/3;
        At  = max(Ao,1e-12);
        Ra  = sum(fa.*rf) / At;
        Rq  = sqrt(sum(fa.*rf.^2) / At);
        Rp  = max(rf);          % peak: max face-averaged roughness
        Rv  = min(rf);          % valley: min face-averaged roughness (face-based for consistency)
        Rt  = Rp + abs(Rv);     % total range
        Rmax= Rt;               % Rmax = Rp + Rv (peak-to-valley span)

        mu  = mean(rv); sg = std(rv);
        Rsk = mean((rv-mu).^3) / max(sg^3,1e-12);
        Rku = mean((rv-mu).^4) / max(sg^4,1e-12);

        SV  = Ao / max(Vol,1e-12);
        R   = (Ao-As) / max(As,1e-12);

        s.label = 'Full Model';
        s.Ao    = Ao;  s.As = As;  s.Vol = Vol;
        s.SV    = SV;  s.R  = R;
        s.Ra    = Ra;  s.Rq = Rq;  s.Rmax = Rmax;
        s.Rp    = Rp;  s.Rv = Rv;  s.Rt   = Rt;
        s.Rsk   = Rsk; s.Rku= Rku;
        s.r_um  = rv;
        s.in_f  = in_f;
        s.nv    = sum(in);
    end

    % ======================================================================
    %  PLOTS
    % ======================================================================
    function drawNorm(app, m)
        ax = app.Ax3D; cla(ax);
        % Use reduced display mesh for smooth interaction; full mesh is
        % used only for roughness computation.
        patch(ax,'Faces',m.Fd,'Vertices',m.Vd, ...
            'FaceColor',[0.48 0.54 0.65],'EdgeColor','none','FaceLighting','flat');
        axis(ax,'equal','tight'); view(ax,45,30);
        lighting(ax,'flat');
        delete(findall(ax,'Type','light'));
        camlight(ax, 45, 30);    % key light  — front-right-up
        camlight(ax,225, 10);    % fill light — back-left
        camlight(ax,  0,-45);    % rim light  — below
        ax.AmbientLightColor = [0.35 0.35 0.35];  % lifts shadows globally
        xlabel(ax,'X (mm)','Color',[0.35 0.35 0.35]);
        ylabel(ax,'Y (mm)','Color',[0.35 0.35 0.35]);
        zlabel(ax,'Z (mm)','Color',[0.35 0.35 0.35]);
        title(ax,'3D Surface Model','Color',[0.10 0.10 0.10],'FontSize',11);
        grid(ax,'on'); ax.GridAlpha=0.15;
    end

    function drawHeat(app, m, s, in_f)
        ax = app.AxHeat; cla(ax);
        if isempty(in_f)
            patch(ax,'Faces',m.F,'Vertices',m.V,'FaceVertexCData',m.r_um, ...
                'FaceColor','interp','EdgeColor','none');
        else
            patch(ax,'Faces',m.F(~in_f,:),'Vertices',m.V, ...
                'FaceColor',[0.88 0.88 0.88],'EdgeColor','none','FaceAlpha',0.35);
            hold(ax,'on');
            patch(ax,'Faces',m.F(in_f,:),'Vertices',m.V,'FaceVertexCData',m.r_um, ...
                'FaceColor','interp','EdgeColor','none');
            hold(ax,'off');
        end
        % Fixed scale: 0–25 µm, jet (blue→red), same for every specimen
        % and every ROI so all heatmaps are directly comparable.
        colormap(ax,'jet');
        clim(ax,[0 25]);
        cb = colorbar(ax);
        cb.Color = [0.35 0.35 0.35];
        cb.Label.String = 'Roughness (µm)  [0–25]';
        cb.Label.Color  = [0.35 0.35 0.35];
        axis(ax,'equal','tight'); view(ax,45,30);
        lighting(ax,'flat');
        delete(findall(ax,'Type','light'));
        camlight(ax, 45, 30);    % key light  — front-right-up
        camlight(ax,225, 10);    % fill light — back-left
        camlight(ax,  0,-45);    % rim light  — below
        ax.AmbientLightColor = [0.35 0.35 0.35];  % lifts shadows globally
        xlabel(ax,'X (mm)','Color',[0.35 0.35 0.35]);
        ylabel(ax,'Y (mm)','Color',[0.35 0.35 0.35]);
        zlabel(ax,'Z (mm)','Color',[0.35 0.35 0.35]);
        if isempty(in_f)
            title(ax,sprintf('Roughness Heatmap  |  Ra=%.3f µm   Rq=%.3f µm',s.Ra,s.Rq), ...
                'Color',[0.10 0.10 0.10],'FontSize',13,'FontWeight','bold');
        else
            title(ax,sprintf('%s  |  Ra=%.3f µm   Rq=%.3f µm',s.label,s.Ra,s.Rq), ...
                'Color',[0.10 0.10 0.10],'FontSize',13,'FontWeight','bold');
        end
        grid(ax,'on'); ax.GridAlpha=0.15;
    end

    function drawStat(app, s)
        ax = app.AxStat; cla(ax);
        ax.Color = [1 1 1];
        histogram(ax,s.r_um,60, ...
            'FaceColor',[0.28 0.54 0.88],'EdgeColor','none', ...
            'Normalization','probability');
        hold(ax,'on');
        xline(ax,s.Ra, 'r-', 'LineWidth',2.5,'Label',sprintf('Ra=%.3f µm',s.Ra),'LabelHorizontalAlignment','left','FontSize',12);
        xline(ax,s.Rq, 'Color',[0.05 0.65 0.05],'LineStyle','--','LineWidth',2,'Label',sprintf('Rq=%.3f µm',s.Rq),'LabelHorizontalAlignment','left','FontSize',12);
        xline(ax,s.Rmax,'m:','LineWidth',1.8,'Label',sprintf('Rmax=%.3f µm',s.Rmax),'LabelHorizontalAlignment','left','FontSize',12);
        hold(ax,'off');
        xlabel(ax,'Roughness deviation r (µm)', ...
            'Color',[0.10 0.10 0.10],'FontSize',13,'FontWeight','bold');
        ylabel(ax,'Probability','Color',[0.10 0.10 0.10],'FontSize',13,'FontWeight','bold');
        title(ax,sprintf('%s  |  Rsk=%.3f   Rku=%.3f',s.label,s.Rsk,s.Rku), ...
            'Color',[0.10 0.10 0.10],'FontSize',13,'FontWeight','bold');
        ax.FontSize=12; ax.XMinorTick='on'; ax.YMinorTick='on';
        ax.XAxis.Color=[0.10 0.10 0.10];
        ax.YAxis.Color=[0.10 0.10 0.10];
        ax.GridColor=[0.70 0.70 0.70];
        grid(ax,'on'); ax.GridAlpha=0.40;
        legend(ax,{sprintf('Ra=%.3f µm',s.Ra), ...
                   sprintf('Rq=%.3f µm',s.Rq), ...
                   sprintf('Rmax=%.3f µm',s.Rmax)}, ...
            'TextColor',[0.10 0.10 0.10], ...
            'Color',[1 1 1],'EdgeColor',[0.70 0.70 0.70],'FontSize',11,'Location','northeast');
    end

    function drawProf(app, m, s)
        ax = app.AxProf; cla(ax);
        % Use only vertices in the current selection
        in   = logical(s.in_f);
        Fr   = m.F(in,:);
        vidx = unique(Fr(:));
        Vsel = m.V(vidx,:);
        rsel = m.r_um(vidx);

        ext  = max(Vsel)-min(Vsel); [~,axi] = max(ext);
        lbx  = {'X','Y','Z'};
        pos  = Vsel(:,axi);
        mn   = min(pos); mx = max(pos);
        nb   = min(40, max(10, floor(numel(rsel)/300)));
        ed   = linspace(mn,mx,nb+1);
        bra  = zeros(1,nb); brq = zeros(1,nb); bp = zeros(1,nb);
        for b = 1:nb
            mk = pos>=ed(b) & pos<ed(b+1);
            if any(mk)
                bra(b) = mean(rsel(mk));
                brq(b) = sqrt(mean(rsel(mk).^2));
            end
            bp(b) = (ed(b)+ed(b+1))/2;
        end
        plot(ax,bp,bra,'Color',[0.28 0.54 0.88],'LineWidth',2, ...
            'Marker','o','MarkerSize',4,'MarkerFaceColor',[0.28 0.54 0.88], ...
            'DisplayName',sprintf('Local Ra  (global=%.3f µm)',s.Ra));
        hold(ax,'on');
        plot(ax,bp,brq,'Color',[0.90 0.40 0.28],'LineWidth',2, ...
            'LineStyle','--','Marker','s','MarkerSize',4, ...
            'DisplayName',sprintf('Local Rq  (global=%.3f µm)',s.Rq));
        yline(ax,s.Ra,'Color',[0.28 0.54 0.88],'LineStyle',':','LineWidth',1.5);
        yline(ax,s.Rq,'Color',[0.90 0.40 0.28],'LineStyle',':','LineWidth',1.5);
        hold(ax,'off');
        ax.Color = [1 1 1];
        xlabel(ax,sprintf('%s-axis position along duct (mm)',lbx{axi}), ...
            'Color',[0.10 0.10 0.10],'FontSize',13,'FontWeight','bold');
        ylabel(ax,'Roughness (µm)','Color',[0.10 0.10 0.10],'FontSize',13,'FontWeight','bold');
        title(ax,sprintf('%s  |  Ra=%.3f µm   Rq=%.3f µm', ...
            s.label,s.Ra,s.Rq),'Color',[0.10 0.10 0.10],'FontSize',13,'FontWeight','bold');
        ax.FontSize=12; ax.XMinorTick='on'; ax.YMinorTick='on';
        ax.XAxis.Color=[0.10 0.10 0.10]; ax.YAxis.Color=[0.10 0.10 0.10];
        ax.GridColor=[0.70 0.70 0.70];
        grid(ax,'on'); ax.GridAlpha=0.40;
        legend(ax,'TextColor',[0.10 0.10 0.10], ...
            'Color',[1 1 1],'EdgeColor',[0.70 0.70 0.70],'FontSize',11,'Location','best');
    end

    function drawHM(app, m)
        vs = m.vs;
        function doHM(ax,hm,sc,cm,ttl,xl,yl)
            cla(ax);
            imagesc(ax,hm.*sc);
            colormap(ax,cm);
            set(ax,'YDir','normal');
            axis(ax,'equal','tight');
            cb = colorbar(ax);
            cb.Color = [0.35 0.35 0.35];
            cb.Label.String = 'Height (µm)';
            cb.Label.Color  = [0.35 0.35 0.35];
            title(ax,ttl,'Color',[0.10 0.10 0.10],'FontSize',10);
            xlabel(ax,xl,'Color',[0.35 0.35 0.35],'FontSize',9);
            ylabel(ax,yl,'Color',[0.35 0.35 0.35],'FontSize',9);
            ax.FontSize=9;
            ax.XAxis.Color=[0.35 0.35 0.35];
            ax.YAxis.Color=[0.35 0.35 0.35];
        end
        doHM(app.AxH1,m.hmXY,vs(3)*1000,'gray', ...
            'XY — top-down  (Z depth)','Y pixels','X pixels');
        doHM(app.AxH2,m.hmXZ,vs(2)*1000,'parula', ...
            'XZ — front  (Y depth)','Z pixels','X pixels');
        doHM(app.AxH3,m.hmYZ,vs(1)*1000,'hot', ...
            'YZ — side  (X depth)','Z pixels','Y pixels');
    end

    % ── Metric cards ─────────────────────────────────────────────────────
    function fillCards(app, s)
        vals = {s.Ra,s.Rq,s.Rmax,s.Rt,s.Rsk,s.Rku, ...
                s.SV,s.R,s.Ao,s.Vol,s.As,s.nv,s.Rp,s.Rv};
        fmts = {'%.3f','%.3f','%.3f','%.3f','%.3f','%.3f', ...
                '%.4f','%.4f','%.1f','%.3f','%.1f','%d','%.3f','%.3f'};
        for k = 1:14
            app.Cards{k}.Text = sprintf(fmts{k}, vals{k});
        end
    end

    % ── Log ──────────────────────────────────────────────────────────────
    function lg(app, msg)
        ts  = datestr(now,'HH:MM:SS');
        cur = app.TxtLog.Value;
        if ischar(cur); cur = {cur}; end
        app.TxtLog.Value = [cur; {sprintf('[%s] %s',ts,msg)}];
        scroll(app.TxtLog,'bottom');
        drawnow;
    end

    end % methods private

    % ======================================================================
    methods (Access = public)
        function app = DuctRoughnessApp
            app.FilePath   = '';
            app.Mesh       = struct();
            app.Stats      = struct();
            app.GlobalCLim = [];
            app.LastROIMask = logical([]);
            build(app);
            registerApp(app,app.UIFigure);
            if nargout==0; clear app; end
        end
        function delete(app)
            delete(app.UIFigure);
        end
    end
end

% ==========================================================================
%  STANDALONE HELPERS  (outside the class)
% ==========================================================================

function out = ternary(cond, a, b)
if cond
    out = a;
else
    out = b;
end
end

function mo = fill3d(mi,mx)
inv = ~mi;
CC  = bwconncomp(inv,6);
mo  = mi;
for c = 1:CC.NumObjects
    if numel(CC.PixelIdxList{c}) <= mx
        mo(CC.PixelIdxList{c}) = true;
    end
end
end

function [data,meta] = nrrd_read(filename)
fid = fopen(filename,'rb');
if fid==-1; error('Cannot open: %s',filename); end
meta = struct(); meta.sp = [];
while true
    line = fgetl(fid);
    if ~ischar(line); break; end
    line = strtrim(line);
    if isempty(line); break; end
    col = strfind(line,':');
    if isempty(col); continue; end
    key = lower(strtrim(line(1:col(1)-1)));
    val = strtrim(line(col(1)+1:end));
    switch key
        case 'type';     meta.type = val;
        case 'sizes';    meta.sizes= str2num(val); %#ok<ST2NM>
        case 'encoding'; meta.enc  = lower(val);
        case 'spacings'; meta.sp   = str2num(val); %#ok<ST2NM>
        case 'space directions'
            nums = sscanf(strrep(strrep(val,'(',' '),')',' '),'%f');
            if numel(nums)>=9
                meta.sp = abs([nums(1) nums(5) nums(9)]);
            end
    end
end
mt = 'uint8';
known = struct('uint8','uint8','uchar','uint8','int16','int16', ...
    'short','int16','uint16','uint16','float','single', ...
    'double','double','int32','int32');
if isfield(meta,'type') && isfield(known,strrep(lower(meta.type),' ','_'))
    mt = known.(strrep(lower(meta.type),' ','_'));
end
enc = 'raw';
if isfield(meta,'enc'); enc = meta.enc; end
if strcmp(enc,'gzip') || strcmp(enc,'gz')
    raw = fread(fid,Inf,'uint8=>uint8'); fclose(fid);
    tg  = [tempname '.gz'];
    f2  = fopen(tg,'wb'); fwrite(f2,raw,'uint8'); fclose(f2);
    of  = gunzip(tg,fileparts(tg)); delete(tg);
    f3  = fopen(of{1},'rb');
    rd  = fread(f3,Inf,[mt '=>' mt]); fclose(f3); delete(of{1});
else
    rd = fread(fid,Inf,[mt '=>' mt]); fclose(fid);
end
if ~isfield(meta,'sizes') || isempty(meta.sizes); data=rd; return; end
sz = meta.sizes(:)';
ex = prod(sz);
if numel(rd)<ex; rd(end+1:ex)=0; end
rd = rd(1:ex);
if numel(sz)==4
    v4 = reshape(rd,sz);
    v3 = zeros(sz(2),sz(3),sz(4),'uint8');
    for L = 1:sz(1)
        sl = squeeze(v4(L,:,:,:));
        v3(sl>0) = L;
    end
    data = v3;
else
    data = reshape(rd,sz);
end
    % ======================================================================
    %  SAVE ALL FIGURES — fixed 1200×900 px, 300 DPI, white background
    %  All tabs exported at the same size so figures can be merged cleanly.
    % ======================================================================
    function cbSaveAll(app)
        if ~isfield(app.Stats,'Ra')
            uialert(app.UIFigure,'Run analysis first.','No Results');
            return;
        end
        od = app.EdiOut.Value;
        if ~exist(od,'dir'); mkdir(od); end
        label = strrep(app.Stats.label,' ','_');
        label = regexprep(label,'[^A-Za-z0-9_]','');
        W = 1200; H = 900; DPI = 300;

        % Fixed figure for off-screen rendering — white background
        function exportAx(sourceAx, fname)
            fig = figure('Visible','off','Color','white', ...
                'Units','pixels','Position',[0 0 W H]);
            newAx = copyobj(sourceAx, fig);
            newAx.Units   = 'normalized';
            newAx.Position = [0.10 0.12 0.82 0.80];
            newAx.Color   = [1 1 1];
            newAx.FontSize = 12;
            newAx.XAxis.Color = [0.10 0.10 0.10];
            newAx.YAxis.Color = [0.10 0.10 0.10];
            if isfield(newAx,'ZAxis')
                newAx.ZAxis.Color = [0.10 0.10 0.10];
            end
            exportgraphics(fig, fname, 'Resolution', DPI, ...
                'BackgroundColor','white');
            close(fig);
            app.lg(sprintf('  Saved: %s', fname));
        end

        app.lg(sprintf('Saving figures for [%s] ...', label));
        exportAx(app.AxHeat, fullfile(od, sprintf('%s_heatmap.png',   label)));
        exportAx(app.AxStat, fullfile(od, sprintf('%s_statistics.png',label)));
        exportAx(app.AxProf, fullfile(od, sprintf('%s_profile.png',   label)));
        app.lg(sprintf('All figures saved to: %s', od));
        uialert(app.UIFigure, sprintf('3 figures saved to:\n%s', od), ...
            'Saved', 'Icon','success');
    end


end
