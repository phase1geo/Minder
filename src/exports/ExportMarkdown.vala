/*
* Copyright (c) 2018-2026 (https://github.com/phase1geo/Minder)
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

public class ExportMarkdown : Export {

  struct Hier {
    public int    spaces;
    public string bullet;
    public Node   node;
  }

  // A connection read from the file, to be created once all nodes exist
  private class Link {
    public string from_id;
    public string to_id;
    public string source_id;
    public string arrow;
    public string label;
    public bool   paired = false;
    public string[] note_lines = {};
  }

  //-------------------------------------------------------------
  // Constructor
  public ExportMarkdown() {
    base( "markdown", _( "Markdown" ), { ".md", ".markdown" }, true, true, false, true );
  }

  private bool handle_directory( string fname, out string mdfile, out string imgdir ) {
    mdfile = fname;
    imgdir = fname;
    if( get_bool( "include-image-links" ) ) {
      var dirname = fname;
      if( fname.has_suffix( ".md" ) ) {
        var parts = fname.split( "." );
        dirname = string.joinv( ".", parts[0:parts.length-1] );
      }
      if( DirUtils.create_with_parents( dirname, 0775 ) == 0 ) {
        imgdir = GLib.Path.build_filename( dirname, "images" );
        if( DirUtils.create_with_parents( imgdir, 0775 ) == 0 ) {
          mdfile = GLib.Path.build_filename( dirname, GLib.Path.get_basename( fname ) );
          return( true );
        }
      }
      return( false );
    }
    return( true );
  }

  //-------------------------------------------------------------
  // Imports the given file to the drawing area.
  public override bool import( string fname, MindMap map, out string error_msg ) {
    var file        = File.new_for_path( fname );
    var current_dir = Path.get_dirname( fname );
    error_msg = "";
    try {

      DataInputStream dis = new DataInputStream( file.read() );
      size_t          len;

      // Read the entire file contents
      var str = dis.read_upto( "\0", 1, out len ) + "\0";

      // Import the text
      import_text( str, map, current_dir );

      map.queue_draw();
      map.changed();

    } catch( IOError err ) {
      error_msg = err.message;
      return( false );
    } catch( Error err ) {
      error_msg = err.message;
      return( false );
    }
    return( true );
  }

  //-------------------------------------------------------------
  // Creates a new node from the given information and attaches
  // it to the specified parent node
  private Node make_node( MindMap map, Node? parent, string bullet, string task, string pre_name, string current_dir, bool attach = true ) {

    NodeImage? image = null;
    var        name  = pre_name;

    try {

      MatchInfo match_info;
      var re = new Regex( """(.*)<img\s+(.*?)/>(.*)""" );

      if( re.match( name, 0, out match_info ) ) {
        var src_re   = new Regex( "src\\s*=\\s*\"(.*?)\"" );
        var pretext  = match_info.fetch( 1 ).strip();
        var attrs    = match_info.fetch( 2 );
        var posttext = match_info.fetch( 3 ).strip();
        name = (pretext == "") ? posttext : (pretext + " " + posttext);
        if( src_re.match( attrs, 0, out match_info ) ) {
          var file  = match_info.fetch( 1 );
          var w_re  = new Regex( "width\\s*=\\s*\"(.*?)\"" );
          var width = 200;
          if( w_re.match( attrs, 0, out match_info ) ) {
            width = int.parse( match_info.fetch( 1 ) );
          }
          if( !Path.is_absolute( file ) ) {
            file = Path.build_filename( current_dir, file );
          }
          image = new NodeImage.from_uri( map.image_manager, "file://" + file, width );
        }
      }

    } catch( RegexError e ) {
    }

    var node = new Node.with_name( map, name, map.layouts.get_default() );

    // Add the style component to the node
    if( parent == null ) {
      node.style = map.global_style;
      if( attach ) {
        map.model.position_root_node( node );
        map.model.add_root( node, -1 );
        map.set_current_node( node );
      }
    } else {
      node.style = StyleInspector.styles.get_style_for_level( (parent.get_level() + 1), null );
      if( attach ) {
        node.attach( parent, (int)parent.children().length, map.get_theme() );
      }
    }

    // Check the bullet type for a sequence
    if( Regex.match_simple( "\\d+\\.", bullet ) && (node.parent != null) ) {
      node.parent.sequence = true;
    }

    // Add the task information, if necessary
    if( task != "" ) {
      node.enable_task( true );
      if( (task == "x") || (task == "X") ) {
        node.set_task_done( true );
      }
    }

    // Add the node image, if necessary
    node.set_image( map.image_manager, image );

    return( node );

  }

  //-------------------------------------------------------------
  // Appends the given string to the name
  public void append_name( Node node, string str ) {
    node.name.text.append_text( " " + str.strip() );
  }

  //-------------------------------------------------------------
  // Append the given string to the note
  public void append_note( Node node, string str ) {
    node.note = "%s\n%s".printf( node.note, str ).strip();
  }

  //-------------------------------------------------------------
  // Converts collected Markdown table rows into a node table.
  private void apply_table_rows( MindMap map, Node? node, Array<string> rows ) {
    if( (node != null) && (rows.length > 0) ) {
      var table = NodeTable.from_markdown( map, rows );
      if( table != null ) node.set_table( table );
    }
    rows.remove_range( 0, rows.length );
  }

  //-------------------------------------------------------------
  // Returns 1 if the current node is a child of the stack node,
  // 0 if the current node is a sibling of the stack node, or -1
  // if it an ancestor of the stack node.
  private int node_compare( int spaces, string bullet, Array<Hier?> stack ) {
    var top_spaces = stack.index( stack.length - 1 ).spaces;
    var top_bullet = stack.index( stack.length - 1 ).bullet;
    if( top_bullet.get_char( 0 ) == '#' ) {
      if( bullet.get_char( 0 ) == '#' ) {
        if( bullet.length == top_bullet.length ) {
          return( 0 );
        } else if( bullet.length > top_bullet.length ) {
          return( 1 );
        } else {
          return( -1 );
        }
      } else {
        return( 1 );
      }
    } else if( (spaces == top_spaces) && (bullet == top_bullet) ) {
      return( 0 );
    } else if( spaces > top_spaces ) {
      return( 1 );
    } else {
      return( -1 );
    }
  }

  //-------------------------------------------------------------
  // Records a connection line found beneath the source node.  Each
  // connection is listed at both of its ends, so the second listing
  // is paired with the first rather than stored again.
  private Link add_link( GenericArray<Link> links, string source_id, string target_id, string symbol, string label ) {

    var link = new Link();
    link.source_id = source_id;
    link.from_id   = (symbol == "←") ? target_id : source_id;
    link.to_id     = (symbol == "←") ? source_id : target_id;
    link.label     = label;

    switch( symbol ) {
      case "↔" :  link.arrow = "both";    break;
      case "—" :  link.arrow = "none";    break;
      default  :  link.arrow = "fromto";  break;
    }

    var directed = (link.arrow == "fromto");

    for( int i=0; i<links.length; i++ ) {
      var other   = links[i];
      var same    = (other.from_id == link.from_id) && (other.to_id == link.to_id);
      var swapped = (other.from_id == link.to_id) && (other.to_id == link.from_id);
      if( !other.paired && (other.source_id != source_id) && (other.arrow == link.arrow) &&
          (other.label == label) && (same || (!directed && swapped)) ) {
        other.paired = true;
        return( other );
      }
    }

    links.add( link );
    return( link );

  }

  //-------------------------------------------------------------
  // Creates the collected connections between the imported nodes.
  private void create_connections( MindMap map, GenericArray<Link> links, HashTable<string,Node> anchors ) {
    for( int i=0; i<links.length; i++ ) {
      var link      = links[i];
      var from_node = anchors.lookup( link.from_id );
      var to_node   = anchors.lookup( link.to_id );
      if( (from_node == null) || (to_node == null) ) continue;
      var conn = new Connection( map, from_node );
      conn.connect_to( to_node );
      conn.style.connection_arrow = link.arrow;
      if( link.label != "" ) {
        conn.change_title( map, link.label );
      }
      if( link.note_lines.length > 0 ) {
        conn.note = string.joinv( "\n", link.note_lines );
      }
      map.connections.add_connection( conn );
    }
  }

  //-------------------------------------------------------------
  // Imports a mindmap from the given text
  private void import_text( string txt, MindMap map, string current_dir ) {

    try {

      var stack   = new Array<Hier?>();
      var lines   = txt.split( "\n" );
      var re      = new Regex( "^(\\s*)((\\-|\\+|\\*|#+|>|\\d+\\.)\\s*)?(\\[([ xX])\\]\\s*)?(.*)$" );
      var current = map.get_current_node();
      var table_rows = new Array<string>();
      Node? table_node = null;

      var anchor_re = new Regex( "<a id=\"node-(\\d+)\"></a>" );
      var link_re   = new Regex( "^(→|←|↔|—)\\s+(?:\\*((?:\\\\.|[^*\\\\])*)\\*\\s+)?\\[(?:\\\\.|[^\\]\\\\])*\\]\\(#node-(\\d+)\\)$" );
      var escape_re = new Regex( "\\\\([\\\\\\[\\]*])" );
      var anchors   = new HashTable<string,Node>( str_hash, str_equal );
      var node_ids  = new HashTable<Node,string>( direct_hash, direct_equal );
      var targets   = new GenericSet<string>( str_hash, str_equal );
      var links     = new GenericArray<Link>();
      var quote_re  = new Regex( "^(\\s*)> ?(.*)$" );

      // The connection whose note may be on the following lines
      Link? note_link   = null;
      int   link_indent = 0;

      // Find all anchors up front since links can point further down
      MatchInfo anchor_info;
      anchor_re.match( txt, 0, out anchor_info );
      while( anchor_info.matches() ) {
        targets.add( anchor_info.fetch( 1 ) );
        anchor_info.next();
      }

      // Populate the stack with the current node, if one exists.  Set the spaces
      // count to -1 so that everything but a new header is added to this node.
      if( current != null ) {
        stack.append_val( {-1, "", current} );
      }

      foreach( string line in lines ) {

        MatchInfo match_info;
        Node      node;

        // A blockquote indented below a connection line is its note
        if( note_link != null ) {
          MatchInfo? quote_info = null;
          // MatchInfo does not copy the string, so keep it in a local
          var quote_line = line.replace( "\r", "" );
          if( quote_re.match( quote_line, 0, out quote_info ) &&
              (quote_info.fetch( 1 ).length > link_indent) ) {
            var text = quote_info.fetch( 2 );
            // Remove the hard line break added by the exporter
            if( text.has_suffix( "  " ) ) {
              text = text.substring( 0, text.length - 2 );
            }
            note_link.note_lines += text;
            continue;
          }
          note_link = null;
        }

        // If we found some useful text, include it here
        if( re.match( line, 0, out match_info ) ) {

          var spaces = match_info.fetch( 1 ).replace( "\t", " " ).length;
          var bullet = match_info.fetch( 3 );
          var task   = match_info.fetch( 5 );
          var str    = match_info.fetch( 6 );
          var stripped = str.strip();

          // Collect table rows for the current node.
          if( (stack.length > 0) && (bullet == "") &&
              NodeTableTextParser.is_markdown_row( stripped ) ) {
            table_node = stack.index( stack.length - 1 ).node;
            table_rows.append_val( stripped );
            continue;
          }

          apply_table_rows( map, table_node, table_rows );
          table_node = null;

          // A connection line must be a list item below an anchored node
          // and must point to an anchor that exists in this file
          MatchInfo? link_info = null;
          if( (stack.length > 0) && ((bullet == "-") || (bullet == "*") || (bullet == "+")) &&
              link_re.match( stripped, 0, out link_info ) ) {
            var source_id = node_ids.lookup( stack.index( stack.length - 1 ).node );
            var target_id = link_info.fetch( 3 );
            if( (source_id != null) && targets.contains( target_id ) ) {
              var label = escape_re.replace( link_info.fetch( 2 ) ?? "", -1, 0, "\\1" );
              link_indent = spaces;
              note_link   = add_link( links, source_id, target_id, link_info.fetch( 1 ), label );
              continue;
            }
          }

          // Remove the anchor from the text, remembering its ID
          string? anchor_id = null;
          MatchInfo? id_info = null;
          if( (bullet != ">") && anchor_re.match( str, 0, out id_info ) ) {
            anchor_id = id_info.fetch( 1 );
            str       = anchor_re.replace( str, -1, 0, "" );
          }

          int ncomp = (stack.length > 0) ? node_compare( spaces, bullet, stack ) : -1;

          // Add note
          if( stripped == "" ) continue;
          if( bullet == ">" ) {
            if( stack.length > 0 ) {
              append_note( stack.index( stack.length - 1 ).node, str );
            }

          // If we don't have a bullet, we are a continuation of the previous line
          } else if( bullet == "" ) {
            append_name( stack.index( stack.length - 1 ).node, str );

          // If the stack is empty
          } else if( stack.length == 0 ) {
            node = make_node( map, null, bullet, task, str, current_dir );
            stack.append_val( {spaces, bullet, node} );

          // Add sibling node
          } else if( ncomp == 0 ) {
            node = make_node( map, stack.index( stack.length - 1 ).node.parent, bullet, task, str, current_dir, true );
            stack.remove_index( stack.length - 1 );
            stack.append_val( {spaces, bullet, node} );

          // Add child node
          } else if( ncomp == 1 ) {
            node = make_node( map, stack.index( stack.length - 1 ).node, bullet, task, str, current_dir );
            stack.append_val( {spaces, bullet, node} );

          // Add ancestor node
          } else {
            while( ncomp == -1 ) {
              stack.remove_index( stack.length - 1 );
              ncomp = (stack.length > 0) ? node_compare( spaces, bullet, stack ) : -1;
            }
            if( stack.length == 0 ) {
              node = make_node( map, null, bullet, task, str, current_dir );
              stack.append_val( {spaces, bullet, node} );
            } else if( ncomp == 0 ) {
              node = make_node( map, stack.index( stack.length - 1 ).node.parent, bullet, task, str, current_dir );
              stack.remove_index( stack.length - 1 );
              stack.append_val( {spaces, bullet, node} );
            } else {
              node = make_node( map, stack.index( stack.length - 1 ).node, bullet, task, str, current_dir );
              stack.append_val( {spaces, bullet, node} );
            }
          }

          if( (anchor_id != null) && (stack.length > 0) ) {
            var anchored = stack.index( stack.length - 1 ).node;
            anchors.insert( anchor_id, anchored );
            node_ids.insert( anchored, anchor_id );
          }

        }

      }

      apply_table_rows( map, table_node, table_rows );
      create_connections( map, links, anchors );

    } catch( GLib.RegexError err ) {
      // TBD
    }

    // TBD

  }

  //-------------------------------------------------------------
  // EXPORTS
  //-------------------------------------------------------------

  //-------------------------------------------------------------
  // Exports the given drawing area to the file of the given name.
  public override bool export( string fname, MindMap map, out string error_msg ) {
    bool retval = true;
    error_msg = "";
    if( send_to_clipboard() ) {
      MinderClipboard.copy_text( export_top_nodes( map, null ) );
    } else {
      string filename, imgdir;
      if( !handle_directory( fname, out filename, out imgdir ) ) return( false );
      var file = File.new_for_path( filename );
      try {
        var os = file.replace( null, false, FileCreateFlags.NONE );
        os.write( export_top_nodes( map, imgdir ).data );
      } catch( Error e ) {
        error_msg = e.message;
        retval = false;
      }
    }
    return( retval );
  }

  //-------------------------------------------------------------
  // Returns true if the given node is at either end of a connection.
  private bool has_connection( Array<Connection> conns, Node node ) {
    for( int i=0; i<conns.length; i++ ) {
      var conn = conns.index( i );
      if( (conn.from_node == node) || (conn.to_node == node) ) {
        return( true );
      }
    }
    return( false );
  }

  //-------------------------------------------------------------
  // Returns the HTML anchor that connection links point to.  Only
  // connected nodes get one.
  private string node_anchor( Array<Connection> conns, Node node ) {
    return( (has_connection( conns, node ) && get_bool( "include-connections" )) ? "<a id=\"node-%d\"></a>".printf( node.id() ) : "" );
  }

  //-------------------------------------------------------------
  // Returns the arrow character for a connection as seen from one
  // of its ends.
  private string connection_arrow( Connection conn, bool from_end ) {
    switch( conn.style.connection_arrow ) {
      case "fromto" :  return( from_end ? "→" : "←" );
      case "tofrom" :  return( from_end ? "←" : "→" );
      case "both"   :  return( "↔" );
      default       :  return( "—" );
    }
  }

  //-------------------------------------------------------------
  // Makes the given text safe to place within a link or emphasis.
  private string escape_inline( string str ) {
    return( str.replace( "\\", "\\\\" ).replace( "[", "\\[" ).replace( "]", "\\]" ).replace( "*", "\\*" ).replace( "\n", " " ).strip() );
  }

  //-------------------------------------------------------------
  // Returns one list item for each connection attached to the node.
  private string export_connections( Array<Connection> conns, Node node, string bullet, string prefix ) {
    var retval = "";
    if( get_bool( "include-connections" ) ) {
      for( int i=0; i<conns.length; i++ ) {
        var conn     = conns.index( i );
        var from_end = (conn.from_node == node);
        if( !from_end && (conn.to_node != node) ) continue;
        var other = from_end ? conn.to_node : conn.from_node;
        if( other == null ) continue;
        var label = (conn.title != null) ? escape_inline( conn.title.text.text ) : "";
        if( label != "" ) {
          label = "*" + label + "* ";
        }
        retval += "%s%s%s %s[%s](#node-%d)\n".printf( prefix, bullet, connection_arrow( conn, from_end ), label, escape_inline( other.name.text.text ), other.id() );

        // The note is written once, beneath the "from" node's listing
        if( from_end && (conn.note != "") ) {
          var quote = prefix + "  > ";
          retval += quote + conn.note.replace( "\n", "  \n" + quote ) + "\n";
        }
      }
    }
    return( retval );
  }

  //-------------------------------------------------------------
  // Draws each of the top-level nodes
  private string export_top_nodes( MindMap map, string? imgdir ) {

    var retval = "";
    var nodes  = map.get_nodes();
    var conns  = map.connections.connections;

    for( int i=0; i<nodes.length; i++ ) {
      var title = "# " + node_anchor( conns, nodes.index( i ) ) + nodes.index( i ).name.text.text + "\n\n";
      retval += title;
      if( nodes.index( i ).note != "" ) {
        var note = "> " + nodes.index( i ).note.replace( "\n", "  \n> " ) + "\n\n";
        retval += note;
      }
      if( nodes.index( i ).table != null ) {
        retval += nodes.index( i ).table.to_markdown() + "\n\n";
      }
      var links = export_connections( conns, nodes.index( i ), "- ", "" );
      if( links != "" ) {
        retval += links + "\n";
      }
      var children = nodes.index( i ).children();
      var child_title_prefix = child_title_prefix( nodes.index( i ), "#" );
      for( int j=0; j<children.length; j++ ) {
        retval += export_node( map.image_manager, conns, children.index( j ), child_title_prefix, imgdir, "" );
      }
    }

    return( retval );

  }

  //-------------------------------------------------------------
  // Copies the given image file to the image directory
  private bool copy_file( string imgdir, string filename ) {
    var basename = GLib.Path.get_basename( filename );
    var lname    = GLib.Path.build_filename( imgdir, basename );
    var rfile    = File.new_for_path( filename );
    var lfile    = File.new_for_path( lname );
    try {
      rfile.copy( lfile, FileCopyFlags.OVERWRITE );
    } catch( Error e ) {
      return( false );
    }
    return( true );
  }

  //-------------------------------------------------------------
  // Checks to see if any of the children of this node are tasks.
  // If any are, the children cannot use Markdown headers.
  private string child_title_prefix( Node node, string parent_title_prefix ) {
    var header_depth = get_scale( "header-depth" );
    var parent_char  = parent_title_prefix.get_char( 0 );
    if( parent_char == '#' ) {
      var node_depth = node.get_depth() + 1;
      if( node_depth <= header_depth ) {
        for( int i=0; i<node.children().length; i++ ) {
          var child = node.children().index( i );
          if( child.is_task() ) {
            return( "- " );
          }
        }
        return( "%s ".printf( string.nfill( node_depth, '#' ) ) );
      }
      return( "- " );
    } else {
      switch( parent_char ) {
        case '-' :  return( "* " );
        case '*' :  return( "+ " );
        default  :  return( "- " );
      }
    }
  }

  //-------------------------------------------------------------
  // Draws the given node and its children to the output stream
  private string export_node( ImageManager im, Array<Connection> conns, Node node, string title_prefix, string? imgdir, string prefix ) {

    var retval = "";
    var title  = prefix + (node.is_in_sequence() ? "%d. ".printf( node.index() + 1 ) : title_prefix);

    if( node.is_task() ) {
      if( node.is_task_done() ) {
        title += "[x] ";
      } else {
        title += "[ ] ";
      }
    }

    if( (node.image != null) && (imgdir != null) && get_bool( "include-image-links" ) ) {
      var file = im.get_file( node.image.id );
      if( copy_file( imgdir, file ) ) {
        var basename = GLib.Path.get_basename( file );
        title += "<img src=\"images/" + basename +
                 "\" alt=\"image\" width=\"" + node.image.width.to_string() +
                 "\" height=\"" + node.image.height.to_string() + "\"/>\n" + prefix + "  ";
      }
    }

    var child_title_prefix = child_title_prefix( node, title_prefix );
    var child_prefix = (title_prefix.get_char( 0 ) == '#') ? "" : (prefix + string.nfill( get_scale( "indent-spaces" ), ' ' ));

    title  += node_anchor( conns, node );
    title  += node.name.text.text.replace( "\n", prefix + " " ) + "\n";
    retval += title;

    if( node.note != "" ) {
      var note = child_prefix + "\n" + child_prefix + "> " + node.note.replace( "\n", "  \n" + child_prefix + "> " ) + "\n";
      retval += note;
    }

    if( node.table != null ) {
      retval += child_prefix + "  " + node.table.to_markdown().replace( "\n", "\n" + child_prefix + "  " ) + "\n";
    }

    // Connections share the list style of any child list items
    var link_bullet = (child_title_prefix.get_char( 0 ) == '#') ? "- " : child_title_prefix;
    var links       = export_connections( conns, node, link_bullet, child_prefix );
    if( links != "" ) {
      // Keep the list from being absorbed into a preceding note or table
      if( (node.note != "") || (node.table != null) ) {
        retval += "\n";
      }
      retval += links;
    }

    retval += "\n";

    var children = node.children();
    for( int i=0; i<children.length; i++ ) {
      retval += export_node( im, conns, children.index( i ), child_title_prefix, imgdir, child_prefix );
    }

    return( retval );

  }

  //-------------------------------------------------------------
  // Add the PNG settings
  public override void add_settings( Grid grid ) {

    add_setting_scale( "header-depth", grid, _( "Use Markdown headers to node depth" ),
      _( "Uses Markdown header syntax for all nodes to a given depth in the tree" ), 1, 6, 1, 1 );

    add_setting_scale( "indent-spaces", grid, _( "Indentation spaces" ),
      _( "Number of spaces to use when indenting" ), 2, 10, 2, 4 );

    add_setting_bool( "include-image-links", grid, _( "Include image links" ),
      _( "Creates a directory containing the Markdown and embedded images" ), false );

    add_setting_bool( "include-connections", grid, _( "Include connections" ), null, false );

  }

  //-------------------------------------------------------------
  // Save the settings
  public override void save_settings( Xml.Node* node ) {

    node->set_prop( "header-depth", get_scale( "header-depth" ).to_string() );
    node->set_prop( "indent-spaces", get_scale( "indent-spaces" ).to_string() );
    node->set_prop( "include-image-links", get_bool( "include-image-links" ).to_string() );
    node->set_prop( "include-connections", get_bool( "include-connections" ).to_string() );

  }

  //-------------------------------------------------------------
  // Load the settings
  public override void load_settings( Xml.Node* node ) {

    var d = node->get_prop( "header-depth" );
    if( d != null ) {
      set_scale( "header-depth", int.parse( d ) );
    }

    var s = node->get_prop( "indent-spaces" );
    if( s != null ) {
      set_scale( "indent-spaces", int.parse( s ) );
    }

    var i = node->get_prop( "include-image-links" );
    if( i != null ) {
      set_bool( "include-image-links", bool.parse( i ) );
    }

    var c = node->get_prop( "include-connections" );
    if( c != null ) {
      set_bool( "include-connections", bool.parse( c ) );
    }

  }

}
