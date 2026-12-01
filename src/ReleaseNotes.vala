/*
* Copyright (c) 2026 (https://github.com/phase1geo/Minder)
*
* This program is free software; you can redistribute it and/or
* modify it under the terms of the GNU General Public
* License as published by the Free Software Foundation; either
* version 2 of the License, or (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
* General Public License for more details.
*
* You should have received a copy of the GNU General Public
* License along with this program; if not, write to the
* Free Software Foundation, Inc., 51 Franklin Street, Fifth Floor,
* Boston, MA 02110-1301 USA
*
* Authored by: Trevor Williams <phase1geo@gmail.com>
*/

using Gtk;

public class ReleaseNotes : Granite.Dialog {

  private TextView   _viewer;
  private TextBuffer _buffer;
  private int        _num_releases = 0;
  private bool       _on_startup   = false;
  private int        _max_releases = 10;

  //-------------------------------------------------------------
  // Displays the release notes window.
  public ReleaseNotes( MainWindow win ) {

    Object(
      title:          _( "Release Notes" ),
      transient_for:  win,
      modal:          true,
      default_width:  800,
      default_height: 600
    );

    _viewer = new TextView() {
      editable      = false,
      cursor_visible = false,
      wrap_mode     = WrapMode.WORD_CHAR,
      left_margin   = 16,
      right_margin  = 16,
      top_margin    = 16,
      bottom_margin = 16
    };

    _buffer = _viewer.buffer;

    create_tags();

    var sw = new ScrolledWindow() {
      halign            = Align.FILL,
      valign            = Align.FILL,
      hexpand           = true,
      vexpand           = true,
      hscrollbar_policy = PolicyType.NEVER,
      child             = _viewer
    };

    get_content_area().append( sw );

    var close_button = (Gtk.Button)add_button( _("Close"), Gtk.ResponseType.CLOSE );
    close_button.clicked.connect(() => {
      destroy();
    });

  }

  //-------------------------------------------------------------
  // Creates the text tags that mimic the HTML elements that were
  // previously rendered by the web view.
  private void create_tags() {

    var table = _buffer.tag_table;

    // <h1> - Release number
    table.add( new TextTag( "h1" ) {
      scale               = 2.0,
      weight              = (int)Pango.Weight.BOLD,
      pixels_below_lines  = 4
    });

    // <p><i>date</i></p>
    table.add( new TextTag( "date" ) {
      style               = Pango.Style.ITALIC,
      pixels_below_lines  = 12
    });

    // <h3> - Section titles (New, Changes, Bug Fixes, ...)
    table.add( new TextTag( "h3" ) {
      scale               = 1.17,
      weight              = (int)Pango.Weight.BOLD,
      pixels_above_lines  = 10,
      pixels_below_lines  = 4
    });

    // "Important" paragraphs
    table.add( new TextTag( "important" ) {
      weight              = (int)Pango.Weight.BOLD,
      foreground          = "#e01b24",
      pixels_above_lines  = 10,
      pixels_below_lines  = 4
    });

    // <li> - hanging indent so that wrapped lines align with the item text
    table.add( new TextTag( "li" ) {
      left_margin         = 40,
      indent              = -16,
      pixels_below_lines  = 3
    });

    // <hr> - a tiny line whose paragraph background fills the full width
    var hr_color = Gdk.RGBA();
    hr_color.parse( "rgba(128,128,128,0.5)" );
    table.add( new TextTag( "hr" ) {
      size_points                = 1.0,
      paragraph_background_rgba  = hr_color
    });

  }

  //-------------------------------------------------------------
  // This should be run on application start, after the UI is available.
  public void startup() {

    var last_release = Minder.settings.get_string( "last-release-note" );
    var show_startup = Minder.settings.get_boolean( "upgrade-release-notes" ) || Minder.force_startup_notes;

    // Set the last release to this current version
    Minder.settings.set_string( "last-release-note", Minder.static_version );

    // If no upgrade has happened, just destroy the class.
    if( !show_startup || (Utils.compare_versions( last_release, Minder.static_version ) != -1) ) {
      destroy();
      return;
    }

    _on_startup = true;

    // Load the XML
    load_xml( last_release );

    // Present the window
    present();

  }

  //-------------------------------------------------------------
  // Displays the last X releases.
  public void show_notes() {

    _on_startup = false;

    // Load the XML
    load_xml( "" );

    // Present the window
    present();

  }

  //-------------------------------------------------------------
  // Opens the appdata file and extract the release notes so that
  // we can output it to the text view.
  private void load_xml( string last_version ) {

    var file = File.new_for_uri( "resource:///io/github/phase1geo/minder/appdata.xml" );

    file.load_contents_async.begin( null, (obj, res) => {
      try {
        uint8[] contents;
        string  etag_out;
        if( file.load_contents_async.end( res, out contents, out etag_out ) ) {
          _buffer.text  = "";
          _num_releases = 0;
          parse_xml( (string)contents, last_version );
        } else {
          stdout.printf( "ERROR: Unable to load resource file contents\n" );
        }
      } catch( Error e ) {
        stdout.printf( "ERROR: %s\n", e.message );
      }
    });

  }

  //-------------------------------------------------------------
  // Parses the release notes contents, adding each release to the
  // text buffer as it is found.
  private bool parse_xml( string contents, string last_version ) {

    Xml.Doc* doc = Xml.Parser.read_memory( contents, contents.length, null, null, (Xml.ParserOption.HUGE | Xml.ParserOption.NOWARNING) );
    if( doc == null ) {
      return( false );
    }

    Xml.Node* root = doc->get_root_element();

    for( Xml.Node* it1 = root->children; it1 != null; it1 = it1->next ) {
      if( (it1->type == Xml.ElementType.ELEMENT_NODE) && (it1->name == "releases") ) {
        for( Xml.Node* it2 = it1->children; it2 != null; it2 = it2->next ) {
          if( (it2->type == Xml.ElementType.ELEMENT_NODE) && (it2->name == "release") ) {
            var version = it2->get_prop( "version" );
            var date    = it2->get_prop( "date" );
            assert( version != null );
            assert( date != null );
            if( ( _on_startup && (Utils.compare_versions( version, last_version ) != 1)) ||
                (!_on_startup && (_num_releases >= _max_releases)) ) {
              delete doc;
              return( true );
            }
            for( Xml.Node* it3 = it2->children; it3 != null; it3 = it3->next ) {
              if( (it3->type == Xml.ElementType.ELEMENT_NODE) && (it3->name == "description") ) {
                add_release( it3, version, date );
                _num_releases++;
              }
            }
          }
        }
      }
    }

    delete doc;

    return( true );

  }

  //-------------------------------------------------------------
  // Appends the text to the end of the buffer, applying the given
  // tag (if specified) to the inserted text.
  private void append( string text, string? tag = null ) {

    TextIter start, end;

    _buffer.get_end_iter( out end );
    var start_offset = end.get_offset();

    _buffer.insert( ref end, text, -1 );

    if( tag != null ) {
      _buffer.get_iter_at_offset( out start, start_offset );
      _buffer.get_end_iter( out end );
      _buffer.apply_tag_by_name( tag, start, end );
    }

  }

  //-------------------------------------------------------------
  // Collapses all runs of whitespace (including the newlines and
  // indentation from the XML source) into single spaces.
  private string normalize( string? text ) {

    string[] words = {};

    if( text == null ) {
      return( "" );
    }

    foreach( var word in text.split_set( " \t\r\n" ) ) {
      if( word != "" ) {
        words += word;
      }
    }

    return( string.joinv( " ", words ) );

  }

  //-------------------------------------------------------------
  // Appends the description information to the text buffer.
  private void add_release( Xml.Node* description, string version, string date ) {

    // Separate this release from the previous one (<br/><hr/><br/>)
    if( _num_releases > 0 ) {
      append( "\n" );
      append( "\n", "hr" );
      append( "\n" );
    }

    append( _( "Release %s" ).printf( version ) + "\n", "h1" );
    append( date + "\n", "date" );

    for( Xml.Node* it = description->children; it != null; it = it->next ) {

      if( it->type != Xml.ElementType.ELEMENT_NODE ) {
        continue;
      }

      switch( it->name ) {

        case "p" :
          var text = normalize( it->get_content() );
          append( text + "\n", text.has_prefix( "Important" ) ? "important" : "h3" );
          break;

        case "ul" :
        case "ol" :
          var num = 1;
          for( Xml.Node* li = it->children; li != null; li = li->next ) {
            if( (li->type == Xml.ElementType.ELEMENT_NODE) && (li->name == "li") ) {
              var marker = (it->name == "ol") ? "%d.".printf( num++ ) : "\u2022";
              append( "%s\t%s\n".printf( marker, normalize( li->get_content() ) ), "li" );
            }
          }
          break;

        default :
          append( normalize( it->get_content() ) + "\n" );
          break;

      }

    }

  }

}
